package funkin.data.backend;

import haxe.Json;
import funkin.data.objects.Note;
import funkin.modding.module.ModuleHandler;
#if HSCRIPT_ALLOWED
import funkin.data.scripts.HScript;
#end
#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * Loads V-Slice event/module class scripts from scripts/events and scripts/modules
 * through Psych's existing SScript-backed HScript class mode. Callback names and
 * event contracts follow official Funkin; unsupported V-Slice Song, Character,
 * Stage and Dialogue class APIs are not loaded by this adapter.
 */
class VSliceScriptRuntime
{
	#if HSCRIPT_ALLOWED
	static var scripts:Array<HScript> = [];
	static var eventHandlers:Map<String, VSliceScriptClassRef> = new Map<String, VSliceScriptClassRef>();
	// Retain reflection-only classes when Haxe dead-code elimination is enabled.
	static var apiClassAnchors:Array<Dynamic> = [
		funkin.modding.module.Module,
		funkin.play.event.SongEvent,
		funkin.play.event.ScriptedSongEvent,
		funkin.play.PlayState,
		funkin.play.GameOverSubState,
		funkin.Conductor
	];
	#end

	public static function load():Void
	{
		#if HSCRIPT_ALLOWED
		if (apiClassAnchors == null) return;
		reset();
			#if (sys && MODS_ALLOWED)
		var visited:Map<String, Bool> = new Map<String, Bool>();
		// V-Slice loads every .hxc below scripts/ (events, modules, songs, stages, characters, any sub folder),
		// so walk the whole tree instead of only scripts/events and scripts/modules.
		var scriptFolders:Array<String> = Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/');
		for (folder in scriptFolders)
			loadDirectory(folder, visited);
			#end
			dispatchCallbacks('onCreate', [{type: 'CREATE'}]);
		#end
	}

	#if HSCRIPT_ALLOWED
	static function loadDirectory(folder:String, visited:Map<String, Bool>):Void
	{
		#if sys
		if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder)) return;
		if (!StringTools.endsWith(folder, '/')) folder += '/';
		var entries:Array<String> = FileSystem.readDirectory(folder);
		entries.sort(function(a:String, b:String):Int return a < b ? -1 : (a > b ? 1 : 0));
		for (entry in entries)
		{
			var path:String = folder + entry;
			if (FileSystem.isDirectory(path))
			{
				loadDirectory(path, visited);
				continue;
			}
			if (!entry.toLowerCase().endsWith('.hxc')) continue;
			if (visited.exists(path)) continue;
			visited.set(path, true);
			loadFile(path);
		}
		#end
	}

	static function loadFile(path:String):Void
	{
		#if sys
		var script:HScript = null;
		var tempPath:String = null;
		try
		{
				// SScript's class mode requires a real file path. Load the original text,
				// adapt callback modifiers in memory, then use a temporary file and remove it.
				var source:String = prepareSource(File.getContent(path));
				var tempDirectory:String = Sys.getEnv('TMPDIR');
				if (tempDirectory == null || tempDirectory.length == 0) tempDirectory = Sys.getEnv('TEMP');
				if (tempDirectory == null || tempDirectory.length == 0) tempDirectory = '.';
				tempPath = haxe.io.Path.join([tempDirectory, 'vslice-psych-' + Std.random(1000000000) + '.hxc']);
				File.saveContent(tempPath, source);
			script = new HScript(null, tempPath, null, path);
			if (FileSystem.exists(tempPath)) FileSystem.deleteFile(tempPath);

			@:privateAccess
			if (script.parsingException != null)
			{
				trace('V-Slice .hxc parse failed (' + path + '): ' + script.parsingException.message);
				script.destroy();
				return;
			}

				scripts.push(script);
				var classNames:Array<String> = script.getScriptClassNames();
				if (classNames.length == 0)
				{
					trace('V-Slice .hxc has no discoverable script classes (' + path + ')');
					scripts.remove(script);
					script.destroy();
					return;
				}
				for (className in classNames)
				{
					var scriptClass:Dynamic = script.getScriptClass(className);
					if (scriptClass == null)
					{
						trace('V-Slice .hxc class proxy unavailable (' + className + ' in ' + path + ')');
						continue;
					}
					var baseObject:Dynamic = scriptClass != null ? Reflect.field(scriptClass, 'superClass') : null;
					if (baseObject == null) continue;

					var moduleId:Dynamic = Reflect.field(baseObject, 'moduleId');
					if (moduleId != null)
					{
						ModuleHandler.registerScriptModule(script, className, Std.string(moduleId));
						trace('V-Slice module registered: ' + Std.string(moduleId) + ' (' + className + ', ' + path + ')');
						continue;
					}

					var eventId:Dynamic = Reflect.field(baseObject, 'id');
					if (eventId != null && Std.string(eventId).length > 0)
					{
						 eventHandlers.set(Std.string(eventId), new VSliceScriptClassRef(script, className, Std.string(eventId)));
						trace('V-Slice event registered: ' + Std.string(eventId) + ' (' + className + ', ' + path + ')');
					}
				}
		}
		catch (e:Dynamic)
		{
			trace('V-Slice .hxc load failed (' + path + '): ' + e);
			if (tempPath != null && FileSystem.exists(tempPath)) FileSystem.deleteFile(tempPath);
			if (script != null)
			{
				scripts.remove(script);
				try script.destroy() catch (ignored:Dynamic) {}
			}
		}
		#else
		trace('V-Slice .hxc loading requires sys targets: ' + path);
		#end
	}

	/**
	 * Upstream SScript requires `override` when a script class redefines an
	 * inherited method. V-Slice .hxc files omit it. Insert the modifier in memory
	 * for known Module/SongEvent callbacks; never modify the user's mod files.
	 */
	static function prepareSource(source:String):String
	{
		var hasModuleBase:Bool = source.indexOf('extends Module') >= 0;
		var hasEventBase:Bool = source.indexOf('extends ScriptedSongEvent') >= 0 || source.indexOf('extends SongEvent') >= 0;
		if (hasModuleBase)
		{
			for (name in ['onScriptEvent', 'onCreate', 'onDestroy', 'onUpdate', 'onPause', 'onResume', 'onSongStart', 'onSongEnd', 'onGameOver', 'onNoteIncoming', 'onNoteHit', 'onNoteMiss', 'onNoteHoldDrop', 'onNoteGhostMiss', 'onStepHit', 'onBeatHit', 'onSongEvent', 'onCountdownStart', 'onCountdownStep', 'onCountdownEnd', 'onSongLoaded', 'onSongRetry', 'onStateChangeEnd'])
				source = addOverride(source, name);
		}
		if (hasEventBase)
		{
				for (name in ['handleEvent', 'getEventSchema', 'getIconPath', 'getTitle', 'onScriptEvent', 'onCreate', 'onDestroy', 'onUpdate', 'onPause', 'onResume', 'onSongStart', 'onSongEnd', 'onGameOver', 'onNoteIncoming', 'onNoteHit', 'onNoteMiss', 'onNoteHoldDrop', 'onNoteGhostMiss', 'onStepHit', 'onBeatHit', 'onSongEvent', 'onCountdownStart', 'onCountdownStep', 'onCountdownEnd', 'onSongLoaded', 'onSongRetry', 'onStateChangeEnd'])
				source = addOverride(source, name);
		}
		return source;
	}

	static function addOverride(source:String, name:String):String
	{
		var alreadyOverridden:EReg = new EReg('((public|private|static)\\s+)?override\\s+(public\\s+)?function\\s+' + name + '\\s*\\(', '');
		if (alreadyOverridden.match(source)) return source;
		var declaration:EReg = new EReg('(function\\s+' + name + '\\s*\\()', 'g');
		return declaration.replace(source, 'override $1');
	}

		static function reset():Void
		{
			dispatchCallbacks('onDestroy', [{type: 'DESTROY'}]);
			ModuleHandler.clear();
		for (script in scripts)
			if (script != null) try script.destroy() catch (e:Dynamic) {}
		scripts = [];
		eventHandlers = new Map<String, VSliceScriptClassRef>();
	}
	#end

	public static function dispatchSongEvent(eventKind:String, jsonValue:String, time:Float):Bool
	{
		#if HSCRIPT_ALLOWED
		var handler:VSliceScriptClassRef = eventHandlers.get(eventKind);
		if (handler == null) return false;
		var payload:Dynamic = {};
		if (jsonValue != null && jsonValue.length > 0)
		{
			try payload = Json.parse(jsonValue) catch (e:Dynamic) payload = {};
		}
			var data:Dynamic = {eventKind: eventKind, time: time, value: payload, activated: true};
			var succeeded:Bool = handler.dispatch('handleEvent', [data]);
			if (succeeded)
				dispatchCallbacks('onSongEvent', [{type: 'SONG_EVENT', eventKind: eventKind, time: time, value: payload}]);
		return succeeded;
		#else
		return false;
		#end
	}

	public static function hasEvent(eventKind:String):Bool
	{
		#if HSCRIPT_ALLOWED
		return eventHandlers.exists(eventKind);
		#else
		return false;
		#end
	}

		public static function onUpdate(elapsed:Float):Void
		{
			#if HSCRIPT_ALLOWED
			dispatchCallbacks('onUpdate', [{type: 'UPDATE', elapsed: elapsed}]);
			#end
		}

		public static function onPause():Void
		{
			#if HSCRIPT_ALLOWED
			dispatchCallbacks('onPause', [{type: 'PAUSE'}]);
			#end
		}

		public static function onResume():Void
		{
			#if HSCRIPT_ALLOWED
			dispatchCallbacks('onResume', [{type: 'RESUME'}]);
			#end
		}

	public static function onSongLoaded():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onSongLoaded', [{type: 'SONG_LOADED'}]);
		#end
	}

	public static function onCountdownStart():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onCountdownStart', [{type: 'COUNTDOWN_START'}]);
		#end
	}

	public static function onCountdownStep(step:Int):Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onCountdownStep', [{type: 'COUNTDOWN_STEP', step: step}]);
		#end
	}

	public static function onCountdownEnd():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onCountdownEnd', [{type: 'COUNTDOWN_END'}]);
		#end
	}

	public static function onGameOver():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onGameOver', [{type: 'GAME_OVER'}]);
		#end
	}

	public static function onSongStart():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onSongStart', [{type: 'SONG_START'}]);
		#end
	}

	public static function onSongEnd():Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onSongEnd', [{type: 'SONG_END'}]);
		#end
	}

	public static function onStepHit(step:Int):Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onStepHit', [{type: 'STEP_HIT', step: step}]);
		#end
	}

	public static function onBeatHit(beat:Int):Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onBeatHit', [{type: 'BEAT_HIT', beat: beat}]);
		#end
	}

		public static function onNoteHit(note:Note, playerSide:Bool):Void
		{
			#if HSCRIPT_ALLOWED
			if (note == null) return;
			dispatchCallbacks('onNoteHit', [{type: 'NOTE_HIT', note: toVSliceNote(note, playerSide)}]);
			#end
		}

		public static function onNoteIncoming(note:Note):Void
		{
			#if HSCRIPT_ALLOWED
			if (note == null) return;
			dispatchCallbacks('onNoteIncoming', [{type: 'NOTE_INCOMING', note: toVSliceNote(note, note.mustPress)}]);
			#end
		}

		public static function onNoteMiss(note:Note):Void
		{
			#if HSCRIPT_ALLOWED
			if (note == null) return;
			var adaptedNote:Dynamic = toVSliceNote(note, note.mustPress);
			dispatchCallbacks('onNoteMiss', [{type: 'NOTE_MISS', note: adaptedNote}]);
			if (note.isSustainNote)
				dispatchCallbacks('onNoteHoldDrop', [{type: 'NOTE_HOLD_DROP', note: adaptedNote}]);
			#end
		}

	public static function onNoteGhostMiss(direction:Int):Void
	{
		#if HSCRIPT_ALLOWED
			dispatchCallbacks('onNoteGhostMiss', [{type: 'NOTE_GHOST_MISS', direction: Std.int(Math.abs(direction)) % 4, note: null}]);
		#end
	}

	#if HSCRIPT_ALLOWED
	static function toVSliceNote(note:Note, playerSide:Bool):Dynamic
	{
		return {
			noteData: {getMustHitNote: function():Bool { return playerSide; }},
			direction: Std.int(Math.abs(note.noteData)) % 4,
			mustPress: playerSide
		};
	}
	#end

		public static function destroy():Void
		{
			#if HSCRIPT_ALLOWED
			reset();
			#end
		}

		#if HSCRIPT_ALLOWED
		static function dispatchCallbacks(functionName:String, args:Array<Dynamic>):Void
		{
			ModuleHandler.dispatch(functionName, args);
			for (handler in eventHandlers)
				if (handler != null) handler.dispatch(functionName, args);
		}
		#end
	}

#if HSCRIPT_ALLOWED
class VSliceScriptClassRef
{
	var script:HScript;
	var className:String;
	var eventKind:String;
	var scriptClass:Dynamic;

	public function new(script:HScript, className:String, eventKind:String)
	{
		this.script = script;
		this.className = className;
		this.eventKind = eventKind;
		this.scriptClass = script.getScriptClass(className);
	}

	public function dispatch(functionName:String, args:Array<Dynamic>):Bool
	{
		if (script == null || scriptClass == null || !hasFunction(functionName)) return false;
		var callArgs:Array<Dynamic> = args == null ? [] : args.copy();
		var fn:Dynamic = scriptClass.listFunctions().get(functionName);
			if (fn != null && fn.args != null && callArgs.length > fn.args.length)
				callArgs = callArgs.slice(0, fn.args.length);
			try
			{
				script.callClassFunction(functionName, callArgs, className);
				return true;
			}
		catch (e:Dynamic)
		{
			trace('V-Slice event ' + eventKind + ' failed: ' + e);
		}
		return false;
	}

	function hasFunction(functionName:String):Bool
	{
		var functions:Dynamic = scriptClass.listFunctions();
		return functions != null && functions.exists(functionName);
	}
}
#end
