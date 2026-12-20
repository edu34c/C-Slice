package objects;

class SustainSplash extends FlxSprite
{
	public static var startCrochet:Float;
	public static var frameRate:Int;

	public var strumNote:StrumNote;
	// The note that owns this activation. Cleared when the splash is killed so
	// an old note cannot accidentally affect a later recycled activation.
	public var ownerNote:Note;

	var timer:FlxTimer;
	var holdShader:objects.NoteSplash.PixelSplashShaderRef;

	public function new():Void
	{
		super();

		x = -50000;
		visible = false;

		frames = Paths.getSparrowAtlas('holdCovers/holdCover-' + ClientPrefs.data.holdSkin);

		animation.addByPrefix('hold', 'holdCover0', 24, true);
		animation.addByPrefix('end', 'holdCoverEnd0', 24, false);
		if(!animation.getNameList().contains("hold")) trace("Hold splash is missing 'hold' anim!");
	}

	/** Cancel delayed work and detach references before this instance is reused. */
	function cancelTimer():Void
	{
		if (timer != null)
		{
			timer.cancel();
			timer = null;
		}
	}

	override function kill():Void
	{
		cancelTimer();

		if (ownerNote != null && ownerNote.noteHoldSplash == this)
			ownerNote.noteHoldSplash = null;

		ownerNote = null;
		strumNote = null;
		visible = false;
		alpha = 0;
		clipRect = null;
		shader = null;
		if (animation != null)
			animation.finishCallback = null;

		super.kill();
	}

	override function destroy():Void
	{
		cancelTimer();
		if (ownerNote != null && ownerNote.noteHoldSplash == this)
			ownerNote.noteHoldSplash = null;
		ownerNote = null;
		strumNote = null;
		super.destroy();
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (strumNote != null)
		{
			setPosition(strumNote.x, strumNote.y);
			visible = strumNote.visible;
			alpha = ClientPrefs.data.holdSplashAlpha - (1 - strumNote.alpha);

			if (animation.curAnim?.name == "hold" && strumNote.animation.curAnim?.name == "static")
				kill();
		}
	}

	public function setupSusSplash(strum:StrumNote, daNote:Note, ?playbackRate:Float = 1):Void
	{
		cancelTimer();

		if (strum == null || daNote == null)
		{
			kill();
			return;
		}

		final lengthToGet:Int = !daNote.isSustainNote ? daNote.tail.length : daNote.parent.tail.length;
		final timeToGet:Float = !daNote.isSustainNote ? daNote.strumTime : daNote.parent.strumTime;
		final timeThingy:Float = (startCrochet * lengthToGet + (timeToGet - Conductor.songPosition + ClientPrefs.data.ratingOffset)) / playbackRate * .001;

		// Reset all per-activation visual state. In particular, never inherit a
		// previous note's RGB shader when the next note has no shader.
		visible = true;
		alpha = 0;
		shader = null;
		clipRect = null;
		strumNote = strum;
		animation.finishCallback = (name:Dynamic) -> kill();

		animation.play('hold', true, false, 0);
		if (animation.curAnim != null)
		{
			animation.curAnim.frameRate = frameRate;
			animation.curAnim.looped = true;
		}
		clipRect = new flixel.math.FlxRect(0, !PlayState.isPixelStage ? 0 : -210, frameWidth, frameHeight);

		if (daNote.shader != null)
		{
			// Each SustainSplash owns its shader; reuse it without retaining stale values.
			if (holdShader == null) holdShader = new objects.NoteSplash.PixelSplashShaderRef();
			shader = holdShader.shader;
			shader.data.r.value = daNote.shader.data.r.value;
			shader.data.g.value = daNote.shader.data.g.value;
			shader.data.b.value = daNote.shader.data.b.value;
			shader.data.mult.value = daNote.shader.data.mult.value;
		}

		alpha = ClientPrefs.data.holdSplashAlpha - (1 - strumNote.alpha);
		offset.set(PlayState.isPixelStage ? 112.5 : 106.25, 100);

		if (!daNote.hitByOpponent && ClientPrefs.data.holdSplashAlpha != 0)
			timer = new FlxTimer().start(timeThingy, (idk:FlxTimer) ->
			{
				timer = null;
				// A killed/recycled splash must not be resurrected by an old timer.
				if (!alive || !exists || strumNote != strum)
					return;

				if (!(daNote.isSustainNote ? daNote.parent.noteSplashData.disabled : daNote.noteSplashData.disabled))
				{
					alpha = ClientPrefs.data.holdSplashAlpha - (1 - strum.alpha);
					animation.play('end', true, false, 0);
					if (animation.curAnim != null)
					{
						animation.curAnim.looped = false;
						animation.curAnim.frameRate = 24;
					}
					clipRect = null;
					return;
				}
				kill();
			});
	}
}
