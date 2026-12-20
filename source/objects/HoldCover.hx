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

	public function new(receptor:StrumNote, hudCamera:FlxCamera)
	{
		super();
		this.receptor = receptor;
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

		if (hudCamera != null)
			cameras = [hudCamera];

		visible = false;
		scrollFactor.set();
	}

	public function showHold():Void
	{
		coverActive = true;
		visible = true;
		if (animation.curAnim == null || animation.curAnim.name != 'hold')
			animation.play('hold', true);
	}

	public function showEnd():Void
	{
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

		coverActive = false;
		visible = false;
		if (animation.curAnim == null || animation.curAnim.name != 'hold')
			animation.play('hold', true);
	}

	private function onAnimationFinished(name:String):Void
	{
		if (name == 'end')
		{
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

		setPosition(receptor.x, receptor.y);
		var opacity:Float = ClientPrefs.data.holdSplashAlpha * receptor.alpha;
		alpha = opacity;
		visible = coverActive && receptor.visible && opacity > 0;
		super.update(elapsed);
	}

	override public function destroy():Void
	{
		coverActive = false;
		receptor = null;
		if (animation != null)
			animation.finishCallback = null;
		shader = null;
		palette = null;
		super.destroy();
	}
}
