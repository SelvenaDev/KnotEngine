package funkin;

/** Compatibility import for V-Slice scripts; values are forwarded to Psych. */
class Conductor
{
	public static var songPosition(get, set):Float;
	public static var stepCrochet(get, never):Float;
	public static var bpm(get, set):Float;

	static function get_songPosition():Float return funkin.data.backend.Conductor.songPosition;
	static function set_songPosition(value:Float):Float return funkin.data.backend.Conductor.songPosition = value;
	static function get_stepCrochet():Float return funkin.data.backend.Conductor.stepCrochet;
	static function get_bpm():Float return funkin.data.backend.Conductor.bpm;
	static function set_bpm(value:Float):Float return funkin.data.backend.Conductor.bpm = value;
}
