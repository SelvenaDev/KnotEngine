package funkin.play;

/** Compatibility name used by V-Slice scripts; forwards to Psych's substate. */
class GameOverSubState
{
	public static var instance(get, never):Dynamic;
	static function get_instance():Dynamic
	{
		return funkin.substates.GameOverSubstate.instance;
	}
}
