package funkin.data.backend;

import haxe.Json;
import funkin.data.backend.Song.SwagSong;
import funkin.data.backend.Section.SwagSection;
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * V-Slice (Funkin' 0.5+) mod compatibility layer.
 *
 * Everything is converted IN MEMORY when the game asks for it, the mod files are never touched:
 *   data/songs/<id>/<id>-metadata.json + <id>-chart.json  ->  Psych-style SwagSong
 *   data/levels/<id>.json                                 ->  Psych-style week (Story / Freeplay)
 *   data/characters/<id>.json                             ->  Psych-style character json
 *   songs/<id>/Inst.ogg, Voices-<char>.ogg                ->  found through Paths.inst / Paths.voices
 *
 * Psych files always win: V-Slice data is only used when the Psych file does not exist.
 */
typedef VSliceEntry =
{
	var id:String;
	var mod:String;
	var dir:String;
	var name:String;
	var metaPath:String;
	var chartPath:String;
	var variations:Array<String>;
	// difficulty -> variation it lives in ('' = the normal files), e.g. "nightmare" -> "erect"
	var diffVar:Map<String, String>;
	// every difficulty of the song, normal ones first, then the variation ones
	var difficulties:Array<String>;
}

class VSliceCompat
{
	static var index:Map<String, VSliceEntry> = null;

	// vocal files of the last converted song:  ["player" => ["bf"], "opponent" => ["dad"]]
	public static var playerVocals:Array<String> = [];
	public static var opponentVocals:Array<String> = [];

	// audio suffix of the last converted song: "erect" -> Inst-erect.ogg, Voices-bf-erect.ogg
	public static var instSuffix:String = '';
	public static var voiceSuffix:String = '';

	public static function resetVariation():Void
	{
		instSuffix = '';
		voiceSuffix = '';
	}

	// story menu title images of V-Slice levels:  weekId => "storymenu/titles/tutorial"
	public static var titleAssets:Map<String, String> = new Map();

	// V-Slice stage ids that exist in the Psych base game under another name
	static var stageNames:Map<String, String> = [
		'mainStage' => 'stage',
		'spookyMansion' => 'spooky',
		'phillyTrain' => 'philly',
		'limoRide' => 'limo',
		'mallXmas' => 'mall',
		'mallEvil' => 'mallEvil',
		'school' => 'school',
		'schoolEvil' => 'schoolEvil',
		'tankmanBattlefield' => 'tank'
	];

	// ------------------------------------------------------------------ index

	public static function rebuildIndex():Void
	{
		index = new Map();
		#if (sys && MODS_ALLOWED)
		// '' = the global mods folder. Disabled mods are skipped, so switching a mod off in the
		// Mods menu also removes its V-Slice songs.
		var roots:Array<String> = [''];
		for (m in Mods.parseList().enabled) roots.push(m + '/');

		for (root in roots)
		{
			var songsDir:String = Paths.mods(root + 'data/songs/');
			if (!FileSystem.exists(songsDir) || !FileSystem.isDirectory(songsDir)) continue;

			for (id in FileSystem.readDirectory(songsDir))
			{
				var dir:String = songsDir + id + '/';
				if (!FileSystem.isDirectory(dir)) continue;
				var meta:String = dir + id + '-metadata.json';
				var chart:String = dir + id + '-chart.json';
				if (!FileSystem.exists(meta) || !FileSystem.exists(chart)) continue;

				var name:String = id;
				try
				{
					var m:Dynamic = Json.parse(File.getContent(meta));
					if (m.songName != null) name = Std.string(m.songName);
				}
				catch (e:Dynamic) {}

				var entry:VSliceEntry = {
					id: id, mod: (root.length > 0 ? root.substr(0, root.length - 1) : ''), dir: dir,
					name: name, metaPath: meta, chartPath: chart,
					variations: [], diffVar: new Map(), difficulties: []
				};
				scanVariations(entry);
				index.set(Paths.formatToSongPath(id), entry);
				var byName:String = Paths.formatToSongPath(name);
				if (!index.exists(byName)) index.set(byName, entry);
			}
		}
		#end
	}

	/** Reads the difficulty lists of the normal files and of every <id>-metadata-<variation>.json (erect, ...). */
	static function scanVariations(entry:VSliceEntry):Void
	{
		#if sys
		function addDiffs(metaFile:String, variation:String):Void
		{
			try
			{
				var m:Dynamic = Json.parse(File.getContent(metaFile));
				if (m.playData == null || m.playData.difficulties == null) return;
				for (d in (m.playData.difficulties : Array<String>))
				{
					var key:String = Paths.formatToSongPath(d);
					if (entry.diffVar.exists(key)) continue;
					entry.diffVar.set(key, variation);
					entry.difficulties.push(key);
				}
			}
			catch (e:Dynamic) {}
		}

		addDiffs(entry.metaPath, '');

		var prefix:String = entry.id + '-metadata-';
		for (file in FileSystem.readDirectory(entry.dir))
		{
			if (!file.startsWith(prefix) || !file.endsWith('.json')) continue;
			var variation:String = file.substr(prefix.length, file.length - prefix.length - 5);
			if (variation.length == 0) continue;
			if (!FileSystem.exists(entry.dir + entry.id + '-chart-' + variation + '.json')) continue;
			entry.variations.push(variation);
			addDiffs(entry.dir + file, variation);
		}
		#end
	}

	public static function find(song:String):VSliceEntry
	{
		if (index == null) rebuildIndex();
		var e:VSliceEntry = index.get(Paths.formatToSongPath(song));
		if (e == null) return null;
		// prefer the mod that is currently active when two mods use the same id
		return e;
	}

	/** Folder name used for audio. "Dad Battle" -> "dadbattle" when it is a V-Slice song, else the normal path. */
	public static function audioId(song:String):String
	{
		var normal:String = Paths.formatToSongPath(song);
		#if (sys && MODS_ALLOWED)
		if (Mods.currentModDirectory != null && FileSystem.exists(Paths.mods(Mods.currentModDirectory + '/songs/' + normal + '/'))) return normal;
		var e:VSliceEntry = find(song);
		if (e != null) return e.id;
		#end
		return normal;
	}

	// ------------------------------------------------------------------ songs

	/** `jsonInput` is Psych style: "bopeebo", "bopeebo-hard". Returns null if this is not a V-Slice song. */
	public static function loadSong(jsonInput:String, ?folder:String):SwagSong
	{
		#if (sys && MODS_ALLOWED)
		// the separate events chart belongs to Psych songs only
		if (jsonInput == 'events') return null;
		var entry:VSliceEntry = find(folder != null ? folder : jsonInput);
		if (entry == null) entry = find(jsonInput);
		if (entry == null) return null;

		var diff:String = 'normal';
		var base:String = Paths.formatToSongPath(entry.id);
		var input:String = Paths.formatToSongPath(jsonInput);
		var nameBase:String = Paths.formatToSongPath(entry.name);
		for (b in [base, nameBase])
		{
			if (input.startsWith(b + '-'))
			{
				diff = input.substr(b.length + 1);
				break;
			}
		}

		try
		{
			var variation:String = entry.diffVar.exists(diff) ? entry.diffVar.get(diff) : '';
			return convertSong(entry, diff, variation);
		}
		catch (e:Dynamic)
		{
			trace('V-Slice song convert failed (' + entry.id + '): ' + e);
		}
		#end
		return null;
	}

	#if sys
	static function convertSong(entry:VSliceEntry, difficulty:String, variation:String = ''):SwagSong
	{
		// erect / nightmare ... live in <id>-metadata-<variation>.json and <id>-chart-<variation>.json
		var metaFile:String = variation == '' ? entry.metaPath : entry.dir + entry.id + '-metadata-' + variation + '.json';
		var chartFile:String = variation == '' ? entry.chartPath : entry.dir + entry.id + '-chart-' + variation + '.json';
		var meta:Dynamic = Json.parse(File.getContent(metaFile));
		var chart:Dynamic = Json.parse(File.getContent(chartFile));

		var play:Dynamic = meta.playData;
		var chars:Dynamic = (play != null) ? play.characters : null;

		// ---- time changes (bpm) ----
		var changes:Array<Dynamic> = (meta.timeChanges != null) ? meta.timeChanges : [{t: 0, bpm: 100}];
		changes.sort(function(a:Dynamic, b:Dynamic) return Std.int(a.t - b.t));
		var startBpm:Float = changes[0].bpm;
		function bpmAt(t:Float):Float
		{
			var b:Float = changes[0].bpm;
			for (c in changes) if (c.t <= t + 1) b = c.bpm;
			return b;
		}

		// ---- notes of the wanted difficulty ----
		var allNotes:Dynamic = chart.notes;
		var notes:Array<Dynamic> = null;
		if (allNotes != null)
		{
			notes = Reflect.field(allNotes, difficulty);
			if (notes == null) notes = Reflect.field(allNotes, 'normal');
			if (notes == null)
			{
				var fields:Array<String> = Reflect.fields(allNotes);
				if (fields.length > 0) notes = Reflect.field(allNotes, fields[0]);
			}
		}
		if (notes == null) notes = [];

		// ---- scroll speed ----
		var speed:Float = 1;
		if (chart.scrollSpeed != null)
		{
			var s:Dynamic = Reflect.field(chart.scrollSpeed, difficulty);
			if (s == null) s = Reflect.field(chart.scrollSpeed, 'default');
			if (s != null) speed = s;
		}

		// ---- length of the song in ms ----
		var endTime:Float = 0;
		for (n in notes) endTime = Math.max(endTime, n.t + (n.l != null ? n.l : 0));
		var events:Array<Dynamic> = (chart.events != null) ? chart.events : [];
		for (e in events) endTime = Math.max(endTime, e.t);

		// ---- sections (4 beats each) ----
		var sections:Array<SwagSection> = [];
		var starts:Array<Float> = [];
		var t:Float = 0;
		var lastBpm:Float = -1;
		while (t <= endTime + 1)
		{
			var bpm:Float = bpmAt(t);
			sections.push({
				sectionNotes: [],
				sectionBeats: 4,
				mustHitSection: true,
				gfSection: false,
				bpm: bpm,
				changeBPM: (lastBpm != -1 && bpm != lastBpm),
				altAnim: false
			});
			starts.push(t);
			lastBpm = bpm;
			t += 240000 / bpm;
		}
		function sectionOf(time:Float):Int
		{
			var i:Int = starts.length - 1;
			while (i > 0 && starts[i] > time + 0.5) i--;
			return i;
		}

		// ---- camera focus events decide mustHitSection / gfSection ----
		var psychEvents:Array<Dynamic> = [];
		var focusSorted:Array<Dynamic> = events.filter(function(e:Dynamic) return e.e == 'FocusCamera');
		focusSorted.sort(function(a:Dynamic, b:Dynamic) return Std.int(a.t - b.t));
		var curChar:Int = 0; // 0 = player, 1 = opponent, 2 = girlfriend
		var fi:Int = 0;
		for (i in 0...sections.length)
		{
			while (fi < focusSorted.length && focusSorted[fi].t <= starts[i] + 1)
			{
				var v:Dynamic = focusSorted[fi].v;
				curChar = Std.isOfType(v, Int) ? cast v : (v != null && v.char != null ? Std.int(v.char) : 0);
				fi++;
			}
			sections[i].mustHitSection = (curChar != 1);
			sections[i].gfSection = (curChar == 2);
		}

		// ---- other events -> the closest Psych events ----
		for (e in events)
		{
			switch (Std.string(e.e))
			{
				case 'PlayAnimation':
					var target:String = Std.string(e.v.target);
					target = switch (target) { case 'bf' | 'boyfriend' | 'player': 'bf'; case 'gf' | 'girlfriend': 'gf'; default: 'dad'; };
					psychEvents.push([e.t, [['Play Animation', Std.string(e.v.anim), target]]]);
				case 'SetCameraBop':
					psychEvents.push([e.t, [['Set Camera Bop', Std.string(e.v.rate), Std.string(e.v.intensity)]]]);
				case 'ZoomCamera':
					if (e.v.zoom != null)
						psychEvents.push([e.t, [['Zoom Camera', Std.string(e.v.zoom), Std.string(e.v.mode)]]]);
				default:
			}
		}

		// ---- notes ----
		for (n in notes)
		{
			var d:Int = Std.int(n.d);
			var si:Int = sectionOf(n.t);
			var sec:SwagSection = sections[si];
			// V-Slice: 0-3 = player, 4-7 = opponent.  Psych: 0-3 = the side that has to hit (mustHit) ...
			var data:Int = sec.mustHitSection ? d : (d + 4) % 8;
			var row:Array<Dynamic> = [n.t, data, (n.l != null ? n.l : 0)];
			if (n.k != null && Std.string(n.k).length > 0) row.push(Std.string(n.k));
			sec.sectionNotes.push(row);
		}

		// ---- characters / stage ----
		var player:String = 'bf';
		var opponent:String = 'dad';
		var gf:String = 'gf';
		var stage:String = 'stage';
		if (chars != null)
		{
			if (chars.player != null) player = chars.player;
			if (chars.opponent != null) opponent = chars.opponent;
			if (chars.girlfriend != null) gf = chars.girlfriend;
		}
		if (play != null && play.stage != null)
		{
			var s:String = Std.string(play.stage);
			stage = stageNames.exists(s) ? stageNames.get(s) : s;
		}

		// audio of the variation:  Inst-erect.ogg  /  Voices-bf-erect.ogg
		instSuffix = variation;
		voiceSuffix = variation;
		if (chars != null && chars.instrumental != null && Std.string(chars.instrumental).length > 0)
			instSuffix = Std.string(chars.instrumental);

		playerVocals = [];
		opponentVocals = [];
		if (chars != null)
		{
			if (chars.playerVocals != null) for (v in (chars.playerVocals : Array<String>)) playerVocals.push(v);
			if (chars.opponentVocals != null) for (v in (chars.opponentVocals : Array<String>)) opponentVocals.push(v);
		}
		if (playerVocals.length == 0) playerVocals.push(player);
		if (opponentVocals.length == 0) opponentVocals.push(opponent);

		var song:SwagSong = {
			song: entry.name,
			notes: sections,
			events: psychEvents,
			bpm: startBpm,
			needsVoices: true,
			speed: speed,
			player1: player,
			player2: opponent,
			gfVersion: gf,
			stage: stage,
			format: 'v-slice'
		};
		return song;
	}
	#end

	/** Voice file for this side ("Player"/"Opponent"): Voices-<char>.ogg from the V-Slice metadata. */
	public static function voiceNames(side:String):Array<String>
	{
		return side == 'Player' ? playerVocals : (side == 'Opponent' ? opponentVocals : []);
	}

	// ------------------------------------------------------------------ levels -> weeks

	/** Adds one Psych week per data/levels/*.json. `into` is WeekData's callback. */
	public static function readLevel(path:String, weekId:String = ''):Dynamic
	{
		#if sys
		try
		{
			var lv:Dynamic = Json.parse(File.getContent(path));
			if (lv.songs == null) return null;
			if (lv.titleAsset != null && weekId.length > 0) titleAssets.set(weekId, Std.string(lv.titleAsset));
			var songs:Array<Dynamic> = [];
			var color:Array<Int> = [146, 113, 253];
			if (lv.background != null && Std.isOfType(lv.background, String))
			{
				var hex:String = StringTools.replace(StringTools.replace(Std.string(lv.background), '#', ''), '0x', '');
				if (hex.length >= 6)
				{
					var rgb:Null<Int> = Std.parseInt('0x' + hex.substr(hex.length - 6));
					if (rgb != null) color = [(rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF];
				}
			}

			var difficulties:String = '';
			for (sid in (lv.songs : Array<String>))
			{
				var icon:String = 'face';
				var name:String = sid;
				var e:VSliceEntry = find(sid);
				if (e != null)
				{
					name = e.name;
					try
					{
						var m:Dynamic = Json.parse(File.getContent(e.metaPath));
						if (m.playData != null && m.playData.characters != null && m.playData.characters.opponent != null)
							icon = m.playData.characters.opponent;
						if (difficulties == '' && e.difficulties.length > 0)
						{
							// normal + variation difficulties: Easy, Normal, Hard, Erect, Nightmare
							var list:Array<String> = [];
							for (d in e.difficulties)
								list.push(d.charAt(0).toUpperCase() + d.substr(1));
							difficulties = list.join(', ');
						}
					}
					catch (err:Dynamic) {}
				}
				songs.push([name, icon, color]);
			}

			return {
				songs: songs,
				weekCharacters: ['', '', ''],
				weekBackground: '',
				weekBefore: '',
				storyName: lv.name != null ? Std.string(lv.name) : 'Level',
				weekName: lv.name != null ? Std.string(lv.name) : 'Level',
				freeplayColor: color,
				startUnlocked: true,
				hiddenUntilUnlocked: false,
				hideStoryMode: false,
				hideFreeplay: false,
				difficulties: difficulties
			};
		}
		catch (e:Dynamic)
		{
			trace('V-Slice level convert failed ($path): $e');
		}
		#end
		return null;
	}

	// ------------------------------------------------------------------ characters

	static function imageExists(p:String):Bool
	{
		return Paths.fileExists('images/$p.png', openfl.utils.AssetType.IMAGE) || Paths.fileExists('images/$p/Animation.json', openfl.utils.AssetType.TEXT);
	}

	/** Finds the image of a V-Slice character; also fixes upper/lower case of folders and files (Android is case sensitive). */
	public static function resolveImage(asset:String):String
	{
		if (imageExists(asset)) return asset;
		#if (sys && MODS_ALLOWED)
		var roots:Array<String> = [Paths.mods(Mods.currentModDirectory + '/images/'), Paths.mods('images/')];
		var parts:Array<String> = asset.split('/');
		for (root in roots)
		{
			var dir:String = root;
			var fixed:Array<String> = [];
			var ok:Bool = true;
			for (i in 0...parts.length)
			{
				if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) { ok = false; break; }
				var want:String = parts[i].toLowerCase();
				var found:String = null;
				for (entry in FileSystem.readDirectory(dir))
				{
					var name:String = (i == parts.length - 1 && entry.toLowerCase().endsWith('.png')) ? entry.substr(0, entry.length - 4) : entry;
					if (name.toLowerCase() == want) { found = name; break; }
				}
				if (found == null) { ok = false; break; }
				fixed.push(found);
				dir += found + '/';
			}
			if (ok)
			{
				var result:String = fixed.join('/');
				if (imageExists(result)) return result;
			}
		}
		#end
		return null;
	}

	/** V-Slice character json text -> Psych CharacterFile (as Dynamic). Returns null when it is not V-Slice. */
	public static function convertCharacter(raw:Dynamic):Dynamic
	{
		if (raw == null || raw.animations == null || raw.assetPath == null) return null; // Psych files use "image"
		// make sure the image really exists. A missing / differently cased file made the
		// character show Flixel's default (Haxe) icon.
		var image:String = resolveImage(Std.string(raw.assetPath));
		if (image == null)
		{
			trace('V-Slice character image not found: ' + raw.assetPath + '  (using the default character instead)');
			return null;
		}

		var anims:Array<Dynamic> = [];
		for (a in (raw.animations : Array<Dynamic>))
		{
			var off:Array<Dynamic> = (a.offsets != null) ? a.offsets : [0, 0];
			anims.push({
				anim: a.name,
				name: a.prefix,
				fps: a.frameRate != null ? Std.int(a.frameRate) : 24,
				loop: a.looped == true,
				indices: a.frameIndices != null ? a.frameIndices : [],
				offsets: [Std.int(off[0]), Std.int(off[1])]
			});
		}

		var icon:String = 'face';
		var pixel:Bool = (raw.isPixel == true);
		if (raw.healthIcon != null && raw.healthIcon.id != null) icon = raw.healthIcon.id;

		var charOffsets:Array<Dynamic> = (raw.offsets != null) ? raw.offsets : [0, 0];
		var camOffsets:Array<Dynamic> = (raw.cameraOffsets != null) ? raw.cameraOffsets : [0, 0];

		return {
			animations: anims,
			image: image,
			scale: raw.scale != null ? raw.scale : 1,
			sing_duration: raw.singTime != null ? (raw.singTime / 4) : 4,
			healthicon: icon,
			position: [charOffsets[0], charOffsets[1]],
			camera_position: [camOffsets[0], camOffsets[1]],
			flip_x: raw.flipX == true,
			no_antialiasing: pixel,
			healthbar_colors: [161, 161, 161],
			vocals_file: ''
		};
	}
}