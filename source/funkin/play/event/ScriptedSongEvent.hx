package funkin.play.event;

/**
 * Base for V-Slice .hxc chart-event classes.
 * Official V-Slice uses HScriptedClass/Polymod here. This Psych port keeps the
 * class name and event contract while SScript provides the runtime class proxy.
 */
class ScriptedSongEvent extends SongEvent
{
	public function new(id:String, ?params:Dynamic)
	{
		super(id, params);
	}
}
