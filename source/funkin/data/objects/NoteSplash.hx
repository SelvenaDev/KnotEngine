package funkin.data.objects;

import funkin.data.backend.animation.KnotAnimationController;

import funkin.data.shaders.RGBPalette;

import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;

typedef NoteSplashConfig = {
	anim:String,
	minFps:Int,
	maxFps:Int,
	offsets:Array<Array<Float>>
}

class NoteSplash extends FlxSprite
{
	public var rgbShader:PixelSplashShaderRef;
	private var idleAnim:String;
	private var _textureLoaded:String = null;
	private var _configLoaded:String = null;
	private var _holdCoverAtlasActive:Bool = false;
	private var _holdCoverAnchorX:Float = 0;
	private var _holdCoverAnchorY:Float = 0;

	public static var defaultNoteSplash(default, never):String = 'noteSplashes/noteSplashes';
	public static var defaultPixelNoteSplash(default, never):String = 'noteSplashes/pixelNoteSplash';
	public static var configs:Map<String, NoteSplashConfig> = new Map<String, NoteSplashConfig>();

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);

		animation = new KnotAnimationController(this);

		var skin:String = null;
		if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) skin = PlayState.SONG.splashSkin;
		else skin = getDefaultSplashSkin();
		
		rgbShader = new PixelSplashShaderRef();
		shader = rgbShader.shader;
		precacheConfig(skin);
		_configLoaded = skin;
		scrollFactor.set();
		//setupNoteSplash(x, y, 0);
	}

	override function destroy()
	{
		configs.clear();
		super.destroy();
	}

	var maxAnims:Int = 2;
		public function setupNoteSplash(x:Float, y:Float, direction:Int = 0, ?note:Note = null) {
			// setupHoldCover temporarily replaces frames with a holdCover atlas.
			// Reload the normal splash atlas before playing a regular splash again.
			if (_holdCoverAtlasActive)
			{
				_textureLoaded = null;
				_configLoaded = null;
				_holdCoverAtlasActive = false;
			}
			setPosition(x - Note.swagWidth * 0.95, y - Note.swagWidth);
		aliveTime = 0;

		var texture:String = null;
		if(note != null && note.noteSplashData.texture != null) texture = note.noteSplashData.texture;
		else if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) texture = PlayState.SONG.splashSkin;
		else texture = getDefaultSplashSkin();
		
		var config:NoteSplashConfig = null;
		if(_textureLoaded != texture)
			config = loadAnims(texture);
		else
			config = precacheConfig(_configLoaded);

		var tempShader:RGBPalette = null;
		if((note == null || note.noteSplashData.useRGBShader) && (PlayState.SONG == null || !PlayState.SONG.disableNoteRGB))
		{
			// If Note RGB is enabled:
			if(note != null && !note.noteSplashData.useGlobalShader)
			{
				tempShader = note.rgbShader.parent;
			}
			else tempShader = Note.globalRgbShaders[direction];
		}

		alpha = ClientPrefs.data.splashAlpha;
		if(note != null) alpha = note.noteSplashData.a;
		rgbShader.copyValues(tempShader);
		// Splash overrides belong to this splash only; changing note.rgbShader
		// here would recolor the note and leak the override into later hits.
		if (tempShader != null && note != null && !note.noteSplashData.useGlobalShader)
			rgbShader.applyColorOverrides(note.noteSplashData.r, note.noteSplashData.g, note.noteSplashData.b);

		if(note != null) antialiasing = note.noteSplashData.antialiasing;
		if(PlayState.isPixelStage || !ClientPrefs.data.antialiasing) antialiasing = false;

		_textureLoaded = texture;
		offset.set(10, 10);

		var animNum:Int = FlxG.random.int(1, maxAnims);
		animation.play('note' + direction + '-' + animNum, true);
		
		var minFps:Int = 22;
		var maxFps:Int = 26;
		if(config != null)
		{
			var animID:Int = direction + ((animNum - 1) * Note.colArray.length);
			//trace('anim: ${animation.curAnim.name}, $animID');
			var offs:Array<Float> = config.offsets[FlxMath.wrap(animID, 0, config.offsets.length-1)];
			offset.x += offs[0];
			offset.y += offs[1];
			minFps = config.minFps;
			maxFps = config.maxFps;
		}
		else
		{
			offset.x += -58;
			offset.y += -55;
		}

		if(animation.curAnim != null)
			animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
	}

	/** Sets up the separate holdCover<color> atlas used by sustain notes. */
	public function setupHoldCover(x:Float, y:Float, direction:Int = 0, ?note:Note = null, endCover:Bool = false):Void
	{
		// Keep the regular splash as a safe fallback for older asset packs.
		setupNoteSplash(x, y, direction, note);

		var color:String = Note.colArray[FlxMath.wrap(direction, 0, Note.colArray.length - 1)];
		color = color.substr(0, 1).toUpperCase() + color.substr(1);
		var skin:String = getHoldCoverSkin(color, false);
		if (endCover)
		{
			var endSkin:String = getHoldCoverSkin(color, true);
			var endFrames = Paths.getSparrowAtlas(endSkin);
			if (endFrames != null)
			{
				skin = endSkin;
				frames = endFrames;
			}
			else
				frames = Paths.getSparrowAtlas(skin);
		}
		else
			frames = Paths.getSparrowAtlas(skin);

		if (frames == null) return;
		_holdCoverAtlasActive = true;
		_holdCoverAnchorX = x;
		_holdCoverAnchorY = y;

		var animationName:String = endCover ? 'holdCoverEnd' : 'holdCover';
		var prefixes:Array<String> = endCover
			? ['pixelHoldCoverEnd' + color, 'pixelHoldCover end ' + color.toLowerCase(), 'pixelHoldCoverEnd ' + color.toLowerCase(), 'pixelHoldCover end',
				'holdCoverEnd' + color, 'holdCover end ' + color.toLowerCase(), 'holdCoverEnd ' + color.toLowerCase(), 'holdCover end']
			: ['pixelHoldCover' + color, 'pixelHoldCover ' + color.toLowerCase(), 'pixelHoldCover' + color.toLowerCase(), 'pixelHoldCover',
				'holdCover' + color, 'holdCover ' + color.toLowerCase(), 'holdCover' + color.toLowerCase(), 'holdCover'];

		for (prefix in prefixes)
		{
			var animFrames:Array<FlxFrame> = [];
			@:privateAccess animation.findByPrefix(animFrames, prefix);
			if (animFrames.length > 0)
			{
				animation.addByPrefix(animationName, prefix, 24, false);
				aliveTime = 0;
				animation.play(animationName, true);
				updateHitbox();
				alignHoldCoverFrame();
				return;
			}
		}

		// The holdCover atlas can exist with a different XML prefix. Do not
		// leave the recycled sprite on the wrong atlas with no animation: restore
		// the regular splash so note splashes never disappear entirely.
		setupNoteSplash(x, y, direction, note);
	}

	private function alignHoldCoverFrame():Void
	{
		if (!_holdCoverAtlasActive || frame == null || frame.frame == null) return;

		var cropWidth:Float = frame.frame.width;
		var cropHeight:Float = frame.frame.height;
		if (frame.angle != FlxFrameAngle.ANGLE_0)
		{
			var unrotatedWidth:Float = cropWidth;
			cropWidth = cropHeight;
			cropHeight = unrotatedWidth;
		}

		// FlxFrame applies frame.offset while drawing. Its draw transform and
		// the centered origin cancel updateHitbox()'s sprite offset, so only
		// the scaled frame offset and cropped half-size belong in this anchor.
		setPosition(
			_holdCoverAnchorX - (frame.offset.x + cropWidth * 0.5) * scale.x,
			_holdCoverAnchorY - (frame.offset.y + cropHeight * 0.5) * scale.y
		);
	}

		public static function getSplashSkinPostfix()
	{
		var skin:String = '';
		if(ClientPrefs.data.splashSkin != ClientPrefs.defaultData.splashSkin)
			skin = '-' + ClientPrefs.data.splashSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadAnims(skin:String, ?animName:String = null):NoteSplashConfig {
		maxAnims = 0;
		frames = Paths.getSparrowAtlas(skin);
		var config:NoteSplashConfig = null;
		if(frames == null)
		{
			skin = defaultNoteSplash + getSplashSkinPostfix();
			frames = Paths.getSparrowAtlas(skin);
			if(frames == null) //if you really need this, you really fucked something up
			{
				skin = defaultNoteSplash;
				frames = Paths.getSparrowAtlas(skin);
			}
		}

		if (skin == defaultPixelNoteSplash + getSplashSkinPostfix() || skin == defaultPixelNoteSplash)
		{
			var pixelColors:Array<String> = ['purple', 'blue', 'green', 'orange'];
			for (i in 0...pixelColors.length)
				animation.addByPrefix('note$i-1', pixelColors[i], 24, false);
			maxAnims = 1;
			_configLoaded = skin;
			return null;
		}

		config = precacheConfig(skin);
		_configLoaded = skin;

		if(animName == null)
			animName = config != null ? config.anim : 'note splash';

		while(true) {
			var animID:Int = maxAnims + 1;
			for (i in 0...Note.colArray.length) {
				if (!addAnimAndCheck('note$i-$animID', '$animName ${Note.colArray[i]} $animID', 24, false)) {
					//trace('maxAnims: $maxAnims');
					return config;
				}
			}
			maxAnims++;
			//trace('currently: $maxAnims');
		}
	}

	private function getDefaultSplashSkin():String
	{
		var skin:String = defaultNoteSplash + getSplashSkinPostfix();
		if (PlayState.isPixelStage)
		{
			var pixelSkin:String = defaultPixelNoteSplash + getSplashSkinPostfix();
			if (hasAtlas(pixelSkin))
				return pixelSkin;
		}
		return skin;
	}

	private function getHoldCoverSkin(color:String, endCover:Bool):String
	{
		var normal:String = 'noteSplashes/holdCover' + (endCover ? 'End' : '') + color;
		if (!PlayState.isPixelStage)
			return normal;

		var pixel:String = 'noteSplashes/pixelHoldCover' + (endCover ? 'End' : '') + color;
		if (hasAtlas(pixel))
			return pixel;
		return normal;
	}

	private function hasAtlas(skin:String):Bool
	{
		return Paths.fileExists('images/' + skin + '.xml', TEXT) && Paths.fileExists('images/' + skin + '.png', IMAGE);
	}

	public static function precacheConfig(skin:String)
	{
		if(configs.exists(skin)) return configs.get(skin);

		var path:String = Paths.getPath('images/$skin.txt', TEXT, true);
		var configFile:Array<String> = CoolUtil.coolTextFile(path);
		if(configFile.length < 1) return null;
		
		var framerates:Array<String> = configFile[1].split(' ');
		var offs:Array<Array<Float>> = [];
		for (i in 2...configFile.length)
		{
			var animOffs:Array<String> = configFile[i].split(' ');
			offs.push([Std.parseFloat(animOffs[0]), Std.parseFloat(animOffs[1])]);
		}

		var config:NoteSplashConfig = {
			anim: configFile[0],
			minFps: Std.parseInt(framerates[0]),
			maxFps: Std.parseInt(framerates[1]),
			offsets: offs
		};
		configs.set(skin, config);
		return config;
	}

	function addAnimAndCheck(name:String, anim:String, ?framerate:Int = 24, ?loop:Bool = false)
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, anim); // adds valid frames to animFrames

		if(animFrames.length < 1) return false;
	
		animation.addByPrefix(name, anim, framerate, loop);
		return true;
	}

	static var aliveTime:Float = 0;
	static var buggedKillTime:Float = 0.5; //automatically kills note splashes if they break to prevent it from flooding your HUD
	override function update(elapsed:Float) {
		aliveTime += elapsed;
		if((animation.curAnim != null && animation.curAnim.finished) ||
			(animation.curAnim == null && aliveTime >= buggedKillTime)) kill();

		super.update(elapsed);
		if (_holdCoverAtlasActive) alignHoldCoverFrame();
	}
}

class PixelSplashShaderRef {
	public var shader:PixelSplashShader = new PixelSplashShader();

	public function copyValues(tempShader:RGBPalette)
	{
		var enabled:Bool = false;
		if(tempShader != null)
			enabled = true;

		if(enabled)
		{
			for (i in 0...3)
			{
				shader.r.value[i] = tempShader.shader.r.value[i];
				shader.g.value[i] = tempShader.shader.g.value[i];
				shader.b.value[i] = tempShader.shader.b.value[i];
			}
			shader.mult.value[0] = tempShader.shader.mult.value[0];
		}
		else shader.mult.value[0] = 0.0;
	}

	public function applyColorOverrides(r:FlxColor, g:FlxColor, b:FlxColor):Void
	{
		if (r != -1) shader.r.value = [r.redFloat, r.greenFloat, r.blueFloat];
		if (g != -1) shader.g.value = [g.redFloat, g.greenFloat, g.blueFloat];
		if (b != -1) shader.b.value = [b.redFloat, b.greenFloat, b.blueFloat];
	}

	public function new()
	{
		shader.r.value = [0, 0, 0];
		shader.g.value = [0, 0, 0];
		shader.b.value = [0, 0, 0];
		shader.mult.value = [1];

		var pixel:Float = 1;
		if(PlayState.isPixelStage) pixel = PlayState.daPixelZoom;
		shader.uBlocksize.value = [pixel, pixel];
		//trace('Created shader ' + Conductor.songPosition);
	}
}

class PixelSplashShader extends FlxShader
{
	@:glFragmentHeader('
		#pragma header
		
		uniform vec3 r;
		uniform vec3 g;
		uniform vec3 b;
		uniform float mult;
		uniform vec2 uBlocksize;

		vec4 flixel_texture2DCustom(sampler2D bitmap, vec2 coord) {
			vec2 blocks = openfl_TextureSize / uBlocksize;
			vec4 color = flixel_texture2D(bitmap, floor(coord * blocks) / blocks);
			if (!hasTransform) {
				return color;
			}

			if(color.a == 0.0 || mult == 0.0) {
				return color * openfl_Alphav;
			}

			vec4 newColor = color;
			newColor.rgb = min(color.r * r + color.g * g + color.b * b, vec3(1.0));
			newColor.a = color.a;
			
			color = mix(color, newColor, mult);
			
			if(color.a > 0.0) {
				return vec4(color.rgb, color.a);
			}
			return vec4(0.0, 0.0, 0.0, 0.0);
		}')

	@:glFragmentSource('
		#pragma header

		void main() {
			gl_FragColor = flixel_texture2DCustom(bitmap, openfl_TextureCoordv);
		}')

	public function new()
	{
		super();
	}
}
