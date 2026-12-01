package funkin.modding.module;

/**
 * Psych-side adaptation of FunkinCrew/Funkin's Module base class.
 * Keep callback names used by V-Slice scripted modules; the dispatcher calls
 * only callbacks that are actually declared in each .hxc class.
 */
class Module
{
	public var active:Bool = true;
	public var moduleId:String = 'UNKNOWN';
	public var priority:Int = 1000;

	public function new(moduleId:String, priority:Int = 1000, ?params:Dynamic)
	{
		this.moduleId = moduleId;
		this.priority = priority;
	}

	public function onScriptEvent(event:Dynamic):Void {}
	public function onCreate(event:Dynamic):Void {}
	public function onDestroy(event:Dynamic):Void {}
	public function onUpdate(event:Dynamic):Void {}
	public function onPause(event:Dynamic):Void {}
	public function onResume(event:Dynamic):Void {}
	public function onSongStart(event:Dynamic):Void {}
	public function onSongEnd(event:Dynamic):Void {}
	public function onGameOver(event:Dynamic):Void {}
	public function onNoteIncoming(event:Dynamic):Void {}
	public function onNoteHit(event:Dynamic):Void {}
	public function onNoteMiss(event:Dynamic):Void {}
	public function onNoteHoldDrop(event:Dynamic):Void {}
	public function onNoteGhostMiss(event:Dynamic):Void {}
	public function onStepHit(event:Dynamic):Void {}
	public function onBeatHit(event:Dynamic):Void {}
	public function onSongEvent(event:Dynamic):Void {}
	public function onCountdownStart(event:Dynamic):Void {}
	public function onCountdownStep(event:Dynamic):Void {}
	public function onCountdownEnd(event:Dynamic):Void {}
	public function onSongLoaded(?event:Dynamic):Void {}
	public function onSongRetry(event:Dynamic):Void {}
	public function onStateChangeEnd(event:Dynamic):Void {}

	public function toString():String
	{
		return 'Module(' + moduleId + ')';
	}
}
