package mobile.data.objects;

import flixel.util.FlxSignal.FlxTypedSignal;

class ExtraOfficial extends MobileInputManager implements IMobileControls
{
	final offsetFir:Int = Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO);
	static inline var EXTRA_ZONE_HEIGHT_RATIO:Float = 0.25;

	// Action Compile Build's Drama
	public var buttonLeft:TouchButton;
	public var buttonDown:TouchButton;
	public var buttonUp:TouchButton;
	public var buttonRight:TouchButton;

	public var buttonExtra:TouchButton = new TouchButton(0, 0, [MobileInputID.EXTRA_1]);
	public var buttonExtra2:TouchButton = new TouchButton(0, 0, [MobileInputID.EXTRA_2]);

	public var instance:MobileInputManager;
	public var onButtonDown:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();
	public var onButtonUp:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();

	var storedButtonsIDs:Map<String, Array<MobileInputID>> = new Map<String, Array<MobileInputID>>();

	/**
	 * Create the zone.
	 */
	public function new(?extraMode:ExtraActions = NONE)
	{
		super();

		for (button in Reflect.fields(this))
		{
			var field = Reflect.field(this, button);
			if (Std.isOfType(field, TouchButton))
				storedButtonsIDs.set(button, Reflect.getProperty(field, 'IDs'));
		}

		switch (extraMode)
		{
			case NONE:
				// lol
			case SINGLE:
				add(buttonExtra = createZone(0, offsetFir, FlxG.width, Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO)));
				case DOUBLE:
					add(buttonExtra2 = createZone(Std.int(FlxG.width / 2), offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO)));
					add(buttonExtra = createZone(0, offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO)));
				case INVISIBLE:
					// Invisible left/right touch zones used by the official layout.
					add(buttonExtra2 = createZone(Std.int(FlxG.width / 2), offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO)));
					add(buttonExtra = createZone(0, offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height * EXTRA_ZONE_HEIGHT_RATIO)));
			}

		for (button in Reflect.fields(this))
		{
			if (Std.isOfType(Reflect.field(this, button), TouchButton))
				Reflect.setProperty(Reflect.getProperty(this, button), 'IDs', storedButtonsIDs.get(button));
		}

		storedButtonsIDs.clear();
		scrollFactor.set();
		updateTrackedButtons();

		instance = this;
	}

	/**
	 * Clean up memory.
	 */
	override function destroy()
	{
		super.destroy();
		onButtonUp.destroy();
		onButtonDown.destroy();

		for (fieldName in Reflect.fields(this))
		{
			var field = Reflect.field(this, fieldName);
			if (Std.isOfType(field, TouchButton))
				Reflect.setField(this, fieldName, FlxDestroyUtil.destroy(field));
		}
	}

  private function createZone(X:Float, Y:Float, Width:Int, Height:Int):TouchButton
	{
		var zone = new TouchButton(X, Y);
		zone.makeGraphic(Width, Height, FlxColor.TRANSPARENT);
		zone.label = new FlxSprite();
		zone.label.makeGraphic(1, 1, FlxColor.TRANSPARENT);
		zone.statusAlphas = [];
		zone.statusIndicatorType = NONE;
		zone.immovable = true;
		zone.solid = zone.moves = false;
		zone.tag = 'EXTRA';
		zone.parentAlpha = zone.alpha;
		zone.onDown.callback = () -> onButtonDown.dispatch(zone);
		zone.onOut.callback = zone.onUp.callback = () -> onButtonUp.dispatch(zone);
		return zone;
  }
}
