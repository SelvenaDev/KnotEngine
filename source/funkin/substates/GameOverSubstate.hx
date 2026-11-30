package funkin.substates;

import funkin.data.backend.WeekData;

import funkin.data.objects.Character;
import flixel.FlxObject;
import flixel.FlxSubState;
import funkin.states.stages.VSliceStage;

import funkin.states.StoryMenuState;
import funkin.states.FreeplayState;

import lime.ui.Haptic;

class GameOverSubstate extends MusicBeatSubstate
{
	public var boyfriend:Character;
	var camFollow:FlxObject;
	var moveCamera:Bool = false;
	var playingDeathSound:Bool = false;

	var stageSuffix:String = "";

	public static var characterName:String = 'bf-dead';
	public static var deathSoundName:String = 'fnf_loss_sfx';
	public static var loopSoundName:String = 'gameOver';
	public static var endSoundName:String = 'gameOverEnd';

	public static var instance:GameOverSubstate;

	public static function resetVariables() {
		characterName = 'bf-dead';
		deathSoundName = 'fnf_loss_sfx';
		loopSoundName = 'gameOver';
		endSoundName = 'gameOverEnd';

		var _song = PlayState.SONG;
		if(_song != null)
		{
			if(_song.gameOverChar != null && _song.gameOverChar.trim().length > 0) characterName = _song.gameOverChar;
			if(_song.gameOverSound != null && _song.gameOverSound.trim().length > 0) deathSoundName = _song.gameOverSound;
			if(_song.gameOverLoop != null && _song.gameOverLoop.trim().length > 0) loopSoundName = _song.gameOverLoop;
			if(_song.gameOverEnd != null && _song.gameOverEnd.trim().length > 0) endSoundName = _song.gameOverEnd;
			if (_song.format == 'v-slice' && (_song.gameOverSound == null || _song.gameOverSound.trim().length == 0) && _song.player1 != null
				&& StringTools.contains(Std.string(_song.player1).toLowerCase(), 'kapi')
				&& Paths.fileExists('sounds/gameplay/gameover/fnf_loss_sfx-kapi.ogg', openfl.utils.AssetType.SOUND))
				deathSoundName = 'gameplay/gameover/fnf_loss_sfx-kapi';
		}
	}

	var charX:Float = 0;
	var charY:Float = 0;
	override function create()
	{
		instance = this;

		if (ClientPrefs.data.gameOverVibration)
			Haptic.vibrate(0, 500);

		Conductor.songPosition = 0;

		var gameOverCharacter:String = characterName;
		var useVSlicePlayerCharacter:Bool = PlayState.SONG != null && PlayState.SONG.format == 'v-slice'
			&& (PlayState.SONG.gameOverChar == null || PlayState.SONG.gameOverChar.trim().length == 0);
		if (useVSlicePlayerCharacter)
			gameOverCharacter = PlayState.instance.boyfriend.curCharacter;
		boyfriend = new Character(PlayState.instance.boyfriend.getScreenPosition().x, PlayState.instance.boyfriend.getScreenPosition().y, gameOverCharacter, true);
		boyfriend.x += boyfriend.positionArray[0] - PlayState.instance.boyfriend.positionArray[0];
		boyfriend.y += boyfriend.positionArray[1] - PlayState.instance.boyfriend.positionArray[1];
		if (useVSlicePlayerCharacter) VSliceStage.applyCharacterStageData(PlayState.instance, boyfriend, 'bf');
		add(boyfriend);

		FlxG.sound.play(Paths.sound(deathSoundName));
		FlxG.camera.scroll.set();
		FlxG.camera.target = null;

		boyfriend.playAnim('firstDeath');

		camFollow = new FlxObject(0, 0, 1, 1);
		// FlxSprite's graphic midpoint ignores draw offsets. V-Slice death animations
		// (Arcade Showdown BF: [100, 493]) shift the visible pixels far from that point.
		var deathMidpoint:FlxPoint = useVSlicePlayerCharacter ? boyfriend.getVSliceVisualMidpoint() : boyfriend.getGraphicMidpoint();
		var cameraOffsetX:Float = useVSlicePlayerCharacter ? 0 : boyfriend.cameraPosition[0];
		var cameraOffsetY:Float = useVSlicePlayerCharacter ? 0 : boyfriend.cameraPosition[1];
		camFollow.setPosition(deathMidpoint.x + cameraOffsetX, deathMidpoint.y + cameraOffsetY);
		deathMidpoint.put();
		add(camFollow);
		if (useVSlicePlayerCharacter)
		{
			FlxG.camera.focusOn(new FlxPoint(camFollow.x, camFollow.y));
			FlxG.camera.follow(camFollow, LOCKON, 1);
			moveCamera = true;
		}
		else
			FlxG.camera.focusOn(new FlxPoint(FlxG.camera.scroll.x + (FlxG.camera.width / 2), FlxG.camera.scroll.y + (FlxG.camera.height / 2)));
		
		PlayState.instance.setOnScripts('inGameOver', true);
		PlayState.instance.callOnScripts('onGameOverStart', []);

		#if mobile
		addTouchPad("NONE", "A_B");
		addTouchPadCamera();
		#end

		super.create();
	}

	public var startedDeath:Bool = false;
	override function update(elapsed:Float)
	{
		super.update(elapsed);

		PlayState.instance.callOnScripts('onUpdate', [elapsed]);

		if (controls.ACCEPT)
		{
			endBullshit();
		}

		if (controls.BACK)
		{
			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
			FlxG.sound.music.stop();
			PlayState.deathCounter = 0;
			PlayState.seenCutscene = false;
			PlayState.chartingMode = false;

			Mods.loadTopMod();
			if (PlayState.isStoryMode)
				MusicBeatState.switchState(new StoryMenuState());
			else
				MusicBeatState.switchState(new FreeplayState());

			FlxG.sound.playMusic(Paths.music('freakyMenu'));
			PlayState.instance.callOnScripts('onGameOverConfirm', [false]);
		}
		
		if (boyfriend.animation.curAnim != null)
		{
			if (boyfriend.animation.curAnim.name == 'firstDeath' && boyfriend.animation.curAnim.finished && startedDeath)
				boyfriend.playAnim('deathLoop');

			if(boyfriend.animation.curAnim.name == 'firstDeath')
			{
				if(boyfriend.animation.curAnim.curFrame >= 12 && !moveCamera)
				{
					FlxG.camera.follow(camFollow, LOCKON, 0.6);
					moveCamera = true;
				}

				if (boyfriend.animation.curAnim.finished && !playingDeathSound)
				{
					startedDeath = true;
					if (PlayState.SONG.stage == 'tank')
					{
						playingDeathSound = true;
						coolStartDeath(0.2);
						
						var exclude:Array<Int> = [];
						//if(!ClientPrefs.cursing) exclude = [1, 3, 8, 13, 17, 21];

						FlxG.sound.play(Paths.sound('jeffGameover/jeffGameover-' + FlxG.random.int(1, 25, exclude)), 1, false, null, true, function() {
							if(!isEnding)
							{
								FlxG.sound.music.fadeIn(0.2, 1, 4);
							}
						});
					}
					else coolStartDeath();
				}
			}
		}
		
		if (FlxG.sound.music.playing)
		{
			Conductor.songPosition = FlxG.sound.music.time;
		}
		PlayState.instance.callOnScripts('onUpdatePost', [elapsed]);
	}

	var isEnding:Bool = false;

	function coolStartDeath(?volume:Float = 1):Void
	{
		FlxG.sound.playMusic(Paths.music(loopSoundName), volume);
	}

	function endBullshit():Void
	{
		if (!isEnding)
		{
			isEnding = true;
			boyfriend.playAnim('deathConfirm', true);
			FlxG.sound.music.stop();
			FlxG.sound.play(Paths.music(endSoundName));
			new FlxTimer().start(0.7, function(tmr:FlxTimer)
			{
				FlxG.camera.fade(FlxColor.BLACK, 2, false, function()
				{
					MusicBeatState.resetState();
				});
			});
			PlayState.instance.callOnScripts('onGameOverConfirm', [true]);
		}
	}

	override function destroy()
	{
		instance = null;
		super.destroy();
	}
}
