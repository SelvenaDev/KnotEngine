package funkin.states.stages;

import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import openfl.utils.AssetType;
import funkin.data.backend.BaseStage;
import funkin.data.backend.Paths;
import funkin.data.backend.VSliceCompat;
import funkin.data.objects.Character;
import funkin.data.scripts.LuaUtils;
import funkin.states.PlayState;

private typedef VSliceStageProp = {
	var sprite:FlxSprite;
	var zIndex:Float;
	var danceEvery:Float;
	var danceCount:Int;
}

private typedef VSliceStageLayer = {
	var sprite:FlxBasic;
	var zIndex:Float;
	var order:Int;
}

/** Basic renderer for declarative props in data/stages/<id>.json. */
class VSliceStage extends BaseStage
{
	var stageProps:Array<VSliceStageProp> = [];

	override function create():Void
	{
		var data:Dynamic = PlayState.instance != null ? PlayState.instance.stageData : null;
		if (data == null || data.vSliceProps == null) return;

		for (raw in (data.vSliceProps : Array<Dynamic>))
		{
			var prop:FlxSprite = createProp(raw);
			if (prop == null)
			{
				trace('V-Slice stage prop skipped: ' + (raw != null && raw.assetPath != null ? Std.string(raw.assetPath) : '(no assetPath)'));
				continue;
			}
			add(prop);
			stageProps.push({
				sprite: prop,
				zIndex: raw.zIndex != null ? raw.zIndex : 0,
				danceEvery: raw.danceEvery != null ? raw.danceEvery : 0,
				danceCount: 0
			});
		}
	}

	function createProp(raw:Dynamic):FlxSprite
	{
		if (raw == null || raw.assetPath == null) return null;
		var asset:String = StringTools.trim(Std.string(raw.assetPath));
		var prop:FlxSprite = new FlxSprite();
		var color:Null<Int> = parseColor(asset);
		if (color != null)
		{
			prop.makeGraphic(1, 1, cast color);
			prop.active = false;
		}
		else
		{
			var image:String = VSliceCompat.resolveImage(asset);
			if (image == null)
			{
				trace('V-Slice stage prop image not found: ' + asset);
				return null;
			}
			var animType:String = raw.animType != null ? Std.string(raw.animType).toLowerCase() : 'sparrow';
			var animations:Array<Dynamic> = raw.animations != null ? cast raw.animations : [];
			var isAnimated:Bool = animations != null && animations.length > 0;
			var pngExists:Bool = Paths.fileExists('images/' + image + '.png', AssetType.IMAGE);

			// Match the official runtime: animation records, not animType alone,
			// determine whether the asset is an atlas or a static texture.
			if (isAnimated)
			{
				if (animType == 'sparrow')
				{
					if (!pngExists || !Paths.fileExists('images/' + image + '.xml', AssetType.TEXT))
					{
						trace('V-Slice animated Sparrow prop is missing PNG/XML: ' + image);
						return null;
					}
					prop.frames = Paths.getSparrowAtlas(image);
				}
				else if (animType == 'packer')
				{
					if (!pngExists || !Paths.fileExists('images/' + image + '.txt', AssetType.TEXT))
					{
						trace('V-Slice animated Packer prop is missing PNG/TXT: ' + image);
						return null;
					}
					prop.frames = Paths.getPackerAtlas(image);
					}
					else
					{
						trace('V-Slice animated stage prop type is not supported by this Psych port: ' + animType + ' (' + image + ')');
						return null;
					}

				for (anim in animations)
				{
					if (anim == null || anim.name == null || anim.prefix == null) continue;
					var name:String = Std.string(anim.name);
					var prefix:String = Std.string(anim.prefix);
					var fps:Int = anim.frameRate != null ? Std.int(anim.frameRate) : 24;
					var looped:Bool = anim.looped == true;
					var indices:Array<Int> = anim.frameIndices != null ? cast anim.frameIndices : [];
					if (indices != null && indices.length > 0)
						prop.animation.addByIndices(name, prefix, indices, '', fps, looped);
					else
						prop.animation.addByPrefix(name, prefix, fps, looped);
				}
				if (raw.startingAnimation != null)
					prop.animation.play(Std.string(raw.startingAnimation));
			}
			else
			{
				if (!pngExists)
				{
					trace('V-Slice stage prop image not found: ' + image);
					return null;
				}
				var graphic = Paths.image(image);
				if (graphic == null)
				{
					trace('V-Slice stage prop could not load: ' + image);
					return null;
				}
				prop.loadGraphic(graphic);
				prop.active = false;
			}
		}

		var pos:Array<Dynamic> = raw.position != null ? cast raw.position : [0, 0];
		if (pos.length >= 2) prop.setPosition(pos[0], pos[1]);
		var scroll:Array<Dynamic> = raw.scroll != null ? cast raw.scroll : [1, 1];
		if (scroll.length >= 2) prop.scrollFactor.set(scroll[0], scroll[1]);
		applyScale(prop, raw.scale);
		prop.alpha = raw.alpha != null ? raw.alpha : 1;
		prop.angle = raw.angle != null ? raw.angle : 0;
		prop.flipX = raw.flipX == true;
		prop.flipY = raw.flipY == true;
		if (raw.color != null)
		{
			var tint:Null<FlxColor> = FlxColor.fromString(Std.string(raw.color));
			if (tint != null) prop.color = tint;
		}
		if (raw.blend != null && StringTools.trim(Std.string(raw.blend)).length > 0)
			prop.blend = LuaUtils.blendModeFromString(Std.string(raw.blend));
		prop.antialiasing = raw.isPixel == true ? false : ClientPrefs.data.antialiasing;
		return prop;
	}

	static function parseColor(value:String):Null<Int>
	{
		var hex:String = StringTools.replace(StringTools.replace(value, '#', ''), '0x', '');
		if (hex.length != 6 && hex.length != 8) return null;
		var parsed:Null<Int> = Std.parseInt('0x' + hex);
		if (parsed == null) return null;
		return hex.length == 6 ? (0xFF000000 | parsed) : parsed;
	}

	static function applyScale(sprite:FlxSprite, value:Dynamic):Void
	{
		if (value == null) return;
		if (Std.isOfType(value, Array))
		{
			var scale:Array<Dynamic> = cast value;
			if (scale.length >= 2) sprite.scale.set(scale[0], scale[1]);
		}
		else
		{
			var amount:Float = value;
			sprite.scale.set(amount, amount);
		}
		sprite.updateHitbox();
	}

	override function createPost():Void
	{
		var state:PlayState = PlayState.instance;
		if (state == null) return;
		applyCharacterStageData(state, state.gf, 'gf');
		applyCharacterStageData(state, state.dad, 'dad');
		applyCharacterStageData(state, state.boyfriend, 'bf');
		reorderLayers(state);
	}

	/** Apply V-Slice positioning/render data to initial or mid-song replacement characters. */
	public static function applyCharacterStageData(state:PlayState, character:Character, id:String):Void
	{
		if (state == null || character == null || state.stageData == null || state.stageData.vSliceCharacters == null) return;
		// Character.loadCharacterFile can leave the default Psych hitbox in place when scale is 1.
		// Refresh from the now-playing animation before converting the V-Slice feet origin.
		character.updateHitbox();
		applyCharacterScale(state, character, id);
		applyCharacterStageProperties(state, character, id);
		alignCharacterFeet(state, character, id);
	}

	/**
	 * V-Slice positions are feet-centers. The official runtime subtracts the character
	 * origin (width / 2, height), then applies the character's global offset. Psych's group.add()
	 * has already added its group position, so assign the world position directly.
	 */
	static function alignCharacterFeet(state:PlayState, character:Character, id:String):Void
	{
		if (character == null) return;
		var stageCharacters:Dynamic = state.stageData.vSliceCharacters;
		var record:Dynamic = stageCharacters != null ? Reflect.field(stageCharacters, id) : null;
		var feet:Dynamic = record != null ? record.position : null;
		if (feet == null || feet.length < 2) return;

		var globalOffsets:Array<Float> = character.positionArray;
		var offsetX:Float = globalOffsets != null && globalOffsets.length > 0 ? globalOffsets[0] : 0;
		var offsetY:Float = globalOffsets != null && globalOffsets.length > 1 ? globalOffsets[1] : 0;
		// Funkin's BaseCharacter.setScale adds global offsets to the feet-origin position;
		// Bopper applies the animation/global-offset difference separately when drawing.
		character.setPosition(feet[0] - character.width * 0.5 + offsetX,
			feet[1] - character.height + offsetY);
	}

	static function applyCharacterScale(state:PlayState, character:FlxSprite, id:String):Void
	{
		var stageCharacters:Dynamic = state.stageData.vSliceCharacters;
		var record:Dynamic = stageCharacters != null ? Reflect.field(stageCharacters, id) : null;
		if (character == null || record == null || record.scale == null) return;
		var feetX:Float = character.x + character.width * 0.5;
		var feetY:Float = character.y + character.height;
		var factor:Float = record.scale;
		character.scale.set(character.scale.x * factor, character.scale.y * factor);
		character.updateHitbox();
		character.setPosition(feetX - character.width * 0.5, feetY - character.height);
	}

	static function applyCharacterStageProperties(state:PlayState, character:Character, id:String):Void
	{
		var stageCharacters:Dynamic = state.stageData.vSliceCharacters;
		var record:Dynamic = stageCharacters != null ? Reflect.field(stageCharacters, id) : null;
		if (character == null || record == null) return;

		if (record.scroll != null && record.scroll.length >= 2)
			character.scrollFactor.set(record.scroll[0], record.scroll[1]);
		if (record.alpha != null) character.alpha = record.alpha;
		if (record.angle != null) character.angle = record.angle;
	}

	function reorderLayers(state:PlayState):Void
	{
		var stageCharacters:Dynamic = state.stageData.vSliceCharacters;
		function charZ(id:String, fallback:Float):Float
		{
			var record:Dynamic = stageCharacters != null ? Reflect.field(stageCharacters, id) : null;
			return record != null && record.zIndex != null ? record.zIndex : fallback;
		}

		var layers:Array<VSliceStageLayer> = [];
		var order:Int = 0;
		for (prop in stageProps)
		{
			layers.push({sprite: prop.sprite, zIndex: prop.zIndex, order: order++});
			state.remove(prop.sprite, true);
		}
		layers.push({sprite: state.gfGroup, zIndex: charZ('gf', 100), order: order++});
		layers.push({sprite: state.dadGroup, zIndex: charZ('dad', 200), order: order++});
		layers.push({sprite: state.boyfriendGroup, zIndex: charZ('bf', 300), order: order++});
		state.remove(state.gfGroup, true);
		state.remove(state.dadGroup, true);
		state.remove(state.boyfriendGroup, true);

		layers.sort(function(a:VSliceStageLayer, b:VSliceStageLayer):Int
		{
			if (a.zIndex < b.zIndex) return -1;
			if (a.zIndex > b.zIndex) return 1;
			return a.order - b.order;
		});
		var index:Int = 0;
		for (layer in layers) insert(index++, layer.sprite);
	}

	override function stepHit():Void
	{
		super.stepHit();
		for (prop in stageProps)
		{
			if (prop.danceEvery <= 0) continue;
			var steps:Int = Std.int(Math.max(1, Math.round(4 * prop.danceEvery)));
			if (curStep % steps != 0) continue;
			var sprite:FlxSprite = prop.sprite;
			if (sprite.animation.getByName('danceLeft') != null && sprite.animation.getByName('danceRight') != null)
			{
				sprite.animation.play((prop.danceCount % 2 == 0) ? 'danceLeft' : 'danceRight');
				prop.danceCount++;
			}
			else if (sprite.animation.getByName('idle') != null)
				sprite.animation.play('idle');
		}
	}
}
