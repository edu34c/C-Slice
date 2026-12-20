package objects;

class SustainSplash extends FlxSprite
{
	public static var startCrochet:Float;
	public static var frameRate:Int;

	public var strumNote:StrumNote;
	// The note that owns this activation. Cleared when the splash is killed so
	// an old note cannot accidentally affect a later recycled activation.
	public var ownerNote:Note;
	// Whether the player's release animation is allowed by the source note settings.
	var playEndAnimation:Bool = true;

	var timer:FlxTimer;
	var holdShader:objects.NoteSplash.PixelSplashShaderRef;

	public function new():Void
	{
		super();

		x = -50000;
		visible = false;

		frames = Paths.getSparrowAtlas('holdCovers/holdCover-' + ClientPrefs.data.holdSkin);

		animation.addByPrefix('start', 'holdCoverStart', 24, false);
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
		playEndAnimation = true;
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

		if (strumNote == null)
		{
			kill();
			return;
		}

		setPosition(strumNote.x, strumNote.y);
		visible = strumNote.visible;
		alpha = ClientPrefs.data.holdSplashAlpha - (1 - strumNote.alpha);

		// A still-active cover is cancelled if its owning sustain tail is
		// removed unexpectedly. Successful completion detaches the owner
		// before playing the release animation.
		if (ownerNote != null && (!ownerNote.alive || !ownerNote.exists))
			kill();
	}

	/** Begin the cover animation, matching V-Slice's playStart(). */
	public function playStart():Void
	{
		if (animation.exists('start'))
		{
			animation.play('start', true, false, 0);
			if (animation.curAnim != null)
			{
				animation.curAnim.frameRate = 24;
				animation.curAnim.looped = false;
			}
		}
		else
			playContinue();
	}

	/** Continue the looping hold animation after the start frame. */
	public function playContinue():Void
	{
		if (!animation.exists('hold'))
		{
			kill();
			return;
		}

		animation.play('hold', true);
		if (animation.curAnim != null)
		{
			animation.curAnim.frameRate = frameRate;
			animation.curAnim.looped = true;
		}
	}

	/** Finish the player's cover, or clean it up when the skin disables the end animation. */
	public function playEnd():Void
	{
		if (ownerNote != null && ownerNote.noteHoldSplash == this)
			ownerNote.noteHoldSplash = null;
		ownerNote = null;

		if (!playEndAnimation || !animation.exists('end'))
		{
			kill();
			return;
		}

		clipRect = null;
		animation.play('end', true, false, 0);
		if (animation.curAnim != null)
		{
			animation.curAnim.looped = false;
			animation.curAnim.frameRate = 24;
		}
	}

	/** V-Slice-style animation transition handling. */
	function onAnimationFinished(name:Dynamic):Void
	{
		if (name == 'start')
			playContinue();
		else if (name == 'end')
			kill();
	}

	public function setupSusSplash(strum:StrumNote, daNote:Note, ?playbackRate:Float = 1):Void
	{
		cancelTimer();

		if (strum == null || daNote == null)
		{
			kill();
			return;
		}

		// Reset all per-activation visual state. In particular, never inherit a
		// previous note's RGB shader or owner when this sprite is recycled.
		ownerNote = null;
		final sourceNote:Note = daNote.isSustainNote && daNote.parent != null ? daNote.parent : daNote;
		playEndAnimation = sourceNote.noteSplashData == null || !sourceNote.noteSplashData.disabled;
		visible = true;
		alpha = 0;
		shader = null;
		clipRect = null;
		strumNote = strum;
		animation.finishCallback = onAnimationFinished;
		playStart();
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


	}
}
