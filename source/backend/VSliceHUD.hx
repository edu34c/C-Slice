package backend;

import states.PlayState;
import objects.Note;
import objects.StrumNote;

/**
 * Native C-Slice implementation of the compact V-Slice mobile receptor layout.
 * It intentionally does not modify Psych HUD objects or score text.
 */
class VSliceHUD
{
	public static inline var STYLE_PSYCH:String = "Psych";
	public static inline var STYLE_VSLICE:String = "V-Slice M";

	public static function isEnabled():Bool
	{
		return ClientPrefs.data.hudStyle == STYLE_VSLICE;
	}

	public static function apply(state:PlayState):Void
	{
		if (!isEnabled() || state == null)
			return;

		if (state.playerStrums == null || state.playerStrums.members == null
			|| state.playerStrums.length < 4)
			return;

		// Recreate the source script's downscroll + middlescroll baseline explicitly.
		// This keeps the layout independent from the user's Psych scroll settings.
		// Player and opponent offsets are read from saved ClientPrefs on every frame.
		var playerBaseX:Float = PlayState.STRUM_X_MIDDLESCROLL + 50 + (FlxG.width / 2);
		var playerBaseY:Float = FlxG.height - 150 + ClientPrefs.data.vSlicePlayerY;
		var spacing:Float = Note.swagWidth;
		var halfSpacing:Float = 85 * 0.5;
		var halfDistance:Float = 270 * 0.5;

		for (i in 0...4)
		{
			var strum:StrumNote = state.playerStrums.members[i];
			if (strum == null)
				continue;

			var x:Float = playerBaseX + (spacing * i) + ClientPrefs.data.vSlicePlayerX;
			if (i < 2)
				x += (i == 0 ? -halfSpacing : halfSpacing) - halfDistance;
			else
				x += (i == 2 ? -halfSpacing : halfSpacing) + halfDistance;

			if (strum.x != x) strum.x = x;
			if (strum.y != playerBaseY) strum.y = playerBaseY;
			if (strum.scale.x != 0.75 || strum.scale.y != 0.75)
			{
				strum.scale.set(0.75, 0.75);
				strum.updateHitbox();
			}
			if (!strum.downScroll) strum.downScroll = true;
		}

		if (ClientPrefs.data.opponentStrums
			&& state.opponentStrums != null
			&& state.opponentStrums.members != null
			&& state.opponentStrums.length >= 4
			&& state.healthBar != null)
		{
			var centerX:Float = state.healthBar.x + ClientPrefs.data.vSliceOpponentX;
			if (ClientPrefs.data.wideScreen)
				centerX -= 10;
			var centerY:Float = state.healthBar.y - 65 + ClientPrefs.data.vSliceOpponentY;

			for (i in 0...4)
			{
				var strum:StrumNote = state.opponentStrums.members[i];
				if (strum == null)
					continue;

				var x:Float = centerX + ((i - 1.5) * 51);
				if (strum.x != x) strum.x = x;
				if (strum.y != centerY) strum.y = centerY;
				if (strum.scale.x != 0.32 || strum.scale.y != 0.32)
				{
					strum.scale.set(0.32, 0.32);
					strum.updateHitbox();
				}
				if (strum.alpha != 1) strum.alpha = 1;
				if (!strum.visible) strum.visible = true;
				if (strum.cameras == null || strum.cameras.length != 1 || strum.cameras[0] != state.camHUD)
					strum.cameras = [state.camHUD];
				if (strum.scrollFactor.x != 1 || strum.scrollFactor.y != 1)
					strum.scrollFactor.set(1, 1);
				if (!strum.downScroll) strum.downScroll = true;
			}
		}

		#if TOUCH_CONTROLS_ALLOWED
		if (state.hitbox != null && state.hitbox.members != null && state.hitbox.length >= 4)
		{
			for (i in 0...4)
			{
				var hint = state.hitbox.members[i];
				var strum = state.playerStrums.members[i];
				if (hint == null || strum == null)
					continue;

				var targetWidth:Float = strum.frameWidth * strum.scale.x * 2;
				var targetHeight:Float = strum.frameHeight * strum.scale.y * 2;
				hint.setSize(targetWidth, targetHeight);
				hint.x = strum.x + (strum.width - targetWidth) * 0.5;
				hint.y = strum.y + (strum.height - targetHeight) * 0.5;
			}
		}
		#end
	}
}
