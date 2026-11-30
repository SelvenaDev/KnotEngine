package funkin.data.backend;

import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import funkin.data.objects.Alphabet;

/**
 * Shared "menu goes away" effect: everything slides left and fades out,
 * then `onDone` is called exactly once.
 *
 * It switches off Alphabet's own x/y lerp first, otherwise the menu layout
 * code pulls the item back every frame and the slide jitters or never moves.
 */
class MenuSlide
{
	public static function out(items:Array<FlxSprite>, onDone:Void->Void, duration:Float = 0.55):Void
	{
		var list:Array<FlxSprite> = [];
		for (item in items)
			if (item != null && item.exists) list.push(item);

		if (list.length == 0)
		{
			if (onDone != null) onDone();
			return;
		}

		var remaining:Int = list.length;
		for (item in list)
		{
			if (Std.isOfType(item, Alphabet))
			{
				var a:Alphabet = cast item;
				a.isMenuItem = false;
				a.isMenuItemCentered = false;
			}

			item.visible = true;
			FlxTween.cancelTweensOf(item);
			FlxTween.tween(item, {x: item.x - FlxG.width - 180, alpha: 0}, duration,
			{
				ease: FlxEase.quadIn,
				onComplete: function(_:FlxTween)
				{
					remaining--;
					if (remaining == 0 && onDone != null) onDone();
				}
			});
		}
	}
}