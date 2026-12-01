package funkin.play;

import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.math.FlxPoint;
import funkin.data.objects.Character;

/**
 * Name-compatible facade for V-Slice .hxc imports. It exposes only the subset
 * of PlayState used by gameplay event/module scripts and forwards to Psych.
 */
class PlayState
{
	public static var instance(get, never):VSlicePlayStateFacade;
	static var cachedFacade:VSlicePlayStateFacade;

	static function get_instance():VSlicePlayStateFacade
	{
		var state:funkin.states.PlayState = funkin.states.PlayState.instance;
		if (state == null) return null;
		if (cachedFacade == null) cachedFacade = new VSlicePlayStateFacade();
		cachedFacade.state = state;
		return cachedFacade;
	}
}

class VSlicePlayStateFacade
{
	public var state:funkin.states.PlayState;

	public var currentStage(get, never):VSliceStageFacade;
	public var cameraFollowPoint(get, never):FlxObject;
	public var camGame(get, never):FlxCamera;
	public var isMinimalMode(get, never):Bool;
	public var playerStrumline(get, never):Dynamic;
	public var opponentStrumline(get, never):Dynamic;

	public function new() {}

	function get_currentStage():VSliceStageFacade
	{
		return state == null ? null : new VSliceStageFacade(state);
	}

	function get_cameraFollowPoint():FlxObject return state != null ? state.camFollow : null;
	function get_camGame():FlxCamera return state != null ? state.camGame : null;
	function get_isMinimalMode():Bool return false;
	function get_playerStrumline():Dynamic return state != null ? state.playerStrums : null;
	function get_opponentStrumline():Dynamic return state != null ? state.opponentStrums : null;
}

class VSliceStageFacade
{
	var state:funkin.states.PlayState;
	public function new(state:funkin.states.PlayState) this.state = state;

	public function getBoyfriend():VSliceCharacterFacade return state != null && state.boyfriend != null ? new VSliceCharacterFacade(state, state.boyfriend, 'bf') : null;
	public function getDad():VSliceCharacterFacade return getOpponent();
	public function getPlayer():VSliceCharacterFacade return getBoyfriend();
	public function getOpponent():VSliceCharacterFacade return state != null && state.dad != null ? new VSliceCharacterFacade(state, state.dad, 'dad') : null;
	public function getGirlfriend():VSliceCharacterFacade return state != null && state.gf != null ? new VSliceCharacterFacade(state, state.gf, 'gf') : null;
}

class VSliceCharacterFacade
{
	var state:funkin.states.PlayState;
	var character:Character;
	var role:String;

	public var cameraFocusPoint(get, never):Dynamic;

	public function new(state:funkin.states.PlayState, character:Character, role:String)
	{
		this.state = state;
		this.character = character;
		this.role = role;
	}

	function get_cameraFocusPoint():Dynamic
	{
		if (character == null) return {x: 0.0, y: 0.0};
		var midpoint:FlxPoint = character.getMidpoint();
		var offsets:Array<Float> = switch (role)
			{
				case 'bf': state.boyfriendCameraOffset;
				case 'gf': state.girlfriendCameraOffset;
				default: state.opponentCameraOffset;
			};
		if (offsets == null) offsets = [0, 0];
		var camX:Float = character.cameraPosition != null && character.cameraPosition.length > 0 ? character.cameraPosition[0] : 0;
		var camY:Float = character.cameraPosition != null && character.cameraPosition.length > 1 ? character.cameraPosition[1] : 0;
		var result:Dynamic = {x: midpoint.x + camX + offsets[0], y: midpoint.y + camY + offsets[1]};
		midpoint.put();
		return result;
	}

	public function getCurrentAnimation():String
	{
		return character != null ? character.getAnimationName() : '';
	}
}
