package objects;

import shaders.RGBPalette;

/**
 * Persistent visual for one receptor. Eight instances are created once per song.
 * Note hits only switch animation/visibility; no per-hit sprite or shader allocations.
 */
class HoldCover extends FlxSprite
{
	private var receptor:StrumNote;
	private var palette:RGBPalette;
	private var pixelStage:Bool;
	private var coverActive:Bool = false;
	private var playerSide:Bool;
	private var trackedSustainEndTime:Float = -1;
	private var fallbackCameras:Array<FlxCamera>;
	private var gameCamera:FlxCamera;
	private var otherCamera:FlxCamera;
	private var emptyCameras:Array<FlxCamera> = [];

	/** Reject null or destroyed cameras without allocating temporary arrays. */
	private function isCameraListUsable(cameraList:Array<FlxCamera>):Bool
	{
		if (cameraList == null || cameraList.length == 0)
			return false;

		for (camera in cameraList)
		{
			if (camera == null || !camera.exists)
				return false;
		}
		return true;
	}

	/** Only treat non-engine cameras as custom receptor cameras. */
	private function hasCustomCamera(cameraList:Array<FlxCamera>):Bool
	{
		if (!isCameraListUsable(cameraList))
			return false;

		for (camera in cameraList)
		{
			if (camera != fallbackCamera && camera != gameCamera && camera != otherCamera)
				return true;
		}
		return false;
	}

	private var fallbackCamera:FlxCamera;

	public function new(receptor:StrumNote, hudCamera:FlxCamera, gameCamera:FlxCamera, otherCamera:FlxCamera, playerSide:Bool)
	{
		super();
		this.receptor = receptor;
		this.playerSide = playerSide;
		this.gameCamera = gameCamera;
		this.otherCamera = otherCamera;
		this.fallbackCamera = hudCamera;
		pixelStage = PlayState.isPixelStage;

		frames = Paths.getSparrowAtlas('holdCovers/holdCover-' + ClientPrefs.data.holdSkin);
		var fps:Int = pixelStage ? 33 : 24;
		animation.addByPrefix('hold', 'holdCover0', fps, true);
		animation.addByPrefix('end', 'holdCoverEnd0', fps, false);
		animation.finishCallback = onAnimationFinished;
		animation.play('hold');

		palette = new RGBPalette();
		if (receptor != null && receptor.rgbShader != null)
		{
			palette.r = receptor.rgbShader.r;
			palette.g = receptor.rgbShader.g;
			palette.b = receptor.rgbShader.b;
		}
		shader = palette.shader;

		if (pixelStage)
		{
			// Match the original P-Slice Pixel Stage treatment: keep the atlas at
			// its native size and use the original clipping/offset values.
			antialiasing = false;
			clipRect = new flixel.math.FlxRect(0, -210, frameWidth, frameHeight);
		}
		else
			antialiasing = ClientPrefs.data.antialiasing;

		offset.set(pixelStage ? 112.5 : 106.25, 100);

		// Keep the normal HUD camera as a fallback, but follow the receptor's
		// camera array whenever a mod assigns or replaces it.
		fallbackCameras = hudCamera != null && hudCamera.exists ? [hudCamera] : null;
		cameras = receptor != null && hasCustomCamera(receptor.cameras)
			? receptor.cameras
			: (isCameraListUsable(fallbackCameras) ? fallbackCameras : emptyCameras);

		visible = false;
		scrollFactor.set();
	}

	public function showHold(sustainEndTime:Float):Void
	{
		// Keep the latest known end time for this lane without allocating per sustain.
		if (sustainEndTime > trackedSustainEndTime)
			trackedSustainEndTime = sustainEndTime;
		coverActive = true;
		visible = true;
		if (animation.curAnim == null || animation.curAnim.name != 'hold')
			animation.play('hold', true);
	}

	public function showEnd():Void
	{
		trackedSustainEndTime = -1;
		coverActive = true;
		visible = true;
		if (animation.curAnim == null || animation.curAnim.name != 'end')
			animation.play('end', true);
	}

	public function hideCover():Void
	{
		// The Lua -test version of Lua I made before making it native-// reference keeps the release animation visible even if the
		// key-release/resume callback arrives while that animation is playing.
		if (animation.curAnim != null && animation.curAnim.name == 'end')
		{
			coverActive = true;
			visible = true;
			return;
		}

		trackedSustainEndTime = -1;
		coverActive = false;
		visible = false;
		if (animation.curAnim == null || animation.curAnim.name != 'hold')
			animation.play('hold', true);
	}

	private function onAnimationFinished(name:String):Void
	{
		if (name == 'end')
		{
			trackedSustainEndTime = -1;
			coverActive = false;
			visible = false;
			animation.play('hold', true);
		}
	}

	override public function update(elapsed:Float):Void
	{
		if (receptor == null || !receptor.exists)
		{
			coverActive = false;
			visible = false;
			super.update(elapsed);
			return;
		}

		// Mods may move receptors to custom cameras (for example camStrum).
		// Reuse the receptor's camera array instead of allocating one every frame.
		var receptorCameras:Array<FlxCamera> = receptor.cameras;
		var targetCameras:Array<FlxCamera> = hasCustomCamera(receptorCameras)
			? receptorCameras
			: (isCameraListUsable(fallbackCameras) ? fallbackCameras : emptyCameras);
		if (cameras != targetCameras)
			cameras = targetCameras;

		// Recover a missed final sustain callback using its chart end time.
		// This keeps active long holds visible and only expires genuinely stale covers.
		if (coverActive && trackedSustainEndTime >= 0 && Conductor.songPosition >= trackedSustainEndTime)
		{
			if (playerSide)
				showEnd();
			else
				hideCover();
		}

		setPosition(receptor.x, receptor.y);
		var opacity:Float = ClientPrefs.data.holdSplashAlpha * receptor.alpha;
		alpha = opacity;
		visible = coverActive && receptor.visible && opacity > 0;
		super.update(elapsed);
	}

	override public function destroy():Void
	{
		coverActive = false;
		trackedSustainEndTime = -1;
		receptor = null;
		fallbackCameras = null;
		fallbackCamera = null;
		gameCamera = null;
		otherCamera = null;
		if (animation != null)
			animation.finishCallback = null;
		shader = null;
		palette = null;
		super.destroy();
	}
}
