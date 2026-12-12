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
	// Stable coordinates captured from the original V-Slice M opponent layout.
	// They are reapplied after sprite updates so confirm frames cannot displace receptors.
	private static var opponentTargetX:Array<Float> = [0, 0, 0, 0];
	private static var opponentTargetY:Array<Float> = [0, 0, 0, 0];
	public static inline var STYLE_PSYCH:String = "Psych";
	public static inline var STYLE_VSLICE:String = "V-Slice M";
	// Independent Pixel sizing for the player, opponent, and sustain pieces.
	public static inline var PIXEL_PLAYER_SCALE:Float = 1.05;
	public static inline var PIXEL_PLAYER_RECEPTOR_SCALE:Float = 1.15;
	public static inline var PIXEL_OPPONENT_SCALE:Float = 0.5;
	public static inline var PIXEL_SUSTAIN_SCALE:Float = 1.0;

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
		var playerBaseX:Float = PlayState.STRUM_X_MIDDLESCROLL + 50 + (FlxG.width / 2);
		var playerBaseY:Float = FlxG.height - 150 - 24;
		var spacing:Float = Note.swagWidth;
		var halfSpacing:Float = 85 * 0.5;
		var halfDistance:Float = 270 * 0.5;
		// Pixel receptors already include daPixelZoom in StrumNote.reloadNote().
		// Do not shrink them again with the compact non-pixel HUD scales.
		var playerStrumScale:Float = PlayState.isPixelStage ? PlayState.daPixelZoom * PIXEL_PLAYER_RECEPTOR_SCALE : 0.75;

		for (i in 0...4)
		{
			var strum:StrumNote = state.playerStrums.members[i];
			if (strum == null)
				continue;

			var x:Float = playerBaseX + (spacing * i);
			if (i < 2)
				x += (i == 0 ? -halfSpacing : halfSpacing) - halfDistance;
			else
				x += (i == 2 ? -halfSpacing : halfSpacing) + halfDistance;

			if (strum.x != x) strum.x = x;
			if (strum.y != playerBaseY) strum.y = playerBaseY;
			if (strum.scale.x != playerStrumScale || strum.scale.y != playerStrumScale)
			{
				strum.scale.set(playerStrumScale, playerStrumScale);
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
			// Keep the opponent receptors slightly closer to the health icons.
			var centerX:Float = state.healthBar.x - 245;
			centerX += 6; // Existing 3 px plus the requested additional 3 px rightward shift.
			if (ClientPrefs.data.wideScreen)
				centerX -= 10;

			for (i in 0...4)
			{
				var strum:StrumNote = state.opponentStrums.members[i];
				if (strum == null || strum.vSliceOpponentLayoutApplied)
					continue;

				// Return to the static frame once, before calculating its final position.
				if (strum.animation.curAnim == null || strum.animation.curAnim.name != 'static')
				{
					strum.resetAnim = 0;
					strum.playAnim('static', true);
				}

				// Apply the opponent layout exactly once; no per-frame positional correction.
				var opponentStrumScale:Float = PlayState.isPixelStage ? PlayState.daPixelZoom * PIXEL_OPPONENT_SCALE : 0.32;
				var strumHeight:Float = strum.frameHeight * opponentStrumScale;
				var centerY:Float = state.healthBar.y + (state.healthBar.bg.height - strumHeight) * 0.5;
				var opponentSpacing:Float = PlayState.isPixelStage ? 53 : 54;
				var x:Float = centerX + ((i - 1.5) * opponentSpacing) + 2;
				opponentTargetX[i] = x;
				opponentTargetY[i] = centerY;

				strum.scale.set(opponentStrumScale, opponentStrumScale);
				strum.updateHitbox();
				strum.x = x;
				strum.y = centerY;
				strum.alpha = 1;
				strum.visible = true;
				strum.cameras = [state.camHUD];
				strum.scrollFactor.set(1, 1);
				strum.downScroll = true;
				strum.vSliceOpponentLayoutApplied = true;
			}
		}

		#if TOUCH_CONTROLS_ALLOWED
		if (state.hitbox != null)
			state.hitbox.applyVSliceStrumLayout(state.playerStrums.members);
		#end
	}

	/**
	 * Reapply only the already-calculated opponent receptor coordinates.
	 * This mirrors the source HUD's onUpdatePost positioning without changing
	 * scale, spacing, alpha, animation, or the original layout calculation.
	 */
	public static function reapplyOpponentPositions(state:PlayState):Void
	{
		if (!isEnabled() || state == null || !ClientPrefs.data.opponentStrums
			|| state.opponentStrums == null || state.opponentStrums.members == null
			|| state.opponentStrums.length < 4)
			return;

		for (i in 0...4)
		{
			var strum:StrumNote = state.opponentStrums.members[i];
			if (strum == null || !strum.vSliceOpponentLayoutApplied)
				continue;

			var targetX:Float = opponentTargetX[i];
			var targetY:Float = opponentTargetY[i];

			if (strum.x != targetX) strum.x = targetX;
			if (strum.y != targetY) strum.y = targetY;
		}
	}
}
