package backend;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;

class CustomFadeTransition extends FlxSubState
{
	public static var finishCallback:Void->Void;

	private var isTransIn:Bool = false;
	private var transBlack:FlxSprite;
	private var loadingText:FlxText;

	private var duration:Float;
	private var elapsedTime:Float = 0;
	private var textStartY:Float = 0;
	private var textTargetY:Float = 0;
	private var finished:Bool = false;

	public function new(duration:Float, isTransIn:Bool)
	{
		this.duration = duration;
		this.isTransIn = isTransIn;
		super();
	}

	override function create()
	{
		var transitionCamera:FlxCamera = null;
		if (FlxG.cameras != null && FlxG.cameras.list != null && FlxG.cameras.list.length > 0)
			transitionCamera = FlxG.cameras.list[FlxG.cameras.list.length - 1];
		else
			transitionCamera = FlxG.camera;

		if (transitionCamera == null)
		{
			super.create();
			trace('[Carlos-Slice] Transition skipped: no active camera.');
			finishTransition();
			return;
		}

		cameras = [transitionCamera];

		var zoom:Float = transitionCamera.zoom;
		if (Math.isNaN(zoom) || zoom <= 0)
			zoom = 1;

		var screenWidth:Int = Std.int(FlxG.width / zoom);
		var screenHeight:Int = Std.int(FlxG.height / zoom);
		if (screenWidth <= 0 || screenHeight <= 0)
		{
			super.create();
			trace('[Carlos-Slice] Transition skipped: invalid screen dimensions.');
			finishTransition();
			return;
		}

		transBlack = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		var horizontalOverscan:Float = 32 / zoom;
		transBlack.setPosition(-horizontalOverscan, 0);
		transBlack.scale.set(screenWidth + horizontalOverscan * 2, screenHeight);
		transBlack.updateHitbox();
		transBlack.scrollFactor.set();
		transBlack.alpha = isTransIn ? 1 : 0;
		add(transBlack);

		loadingText = new FlxText(0, 0, 0, 'LOADING...', 24);
		loadingText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, RIGHT);
		loadingText.antialiasing = true;
		loadingText.scrollFactor.set();
		loadingText.updateHitbox();

		var margin:Float = 22 / zoom;
		loadingText.x = Math.max(margin, screenWidth - loadingText.width - margin);
		textTargetY = Math.max(margin, screenHeight - loadingText.height - margin);
		textStartY = screenHeight + margin;
		loadingText.y = isTransIn ? textTargetY : textStartY;
		loadingText.alpha = isTransIn ? 1 : 0;
		add(loadingText);

		super.create();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (finished || transBlack == null || loadingText == null)
			return;

		elapsedTime += Math.max(0, elapsed);
		var progress:Float = duration > 0 ? FlxMath.bound(elapsedTime / duration, 0, 1) : 1;

		if (isTransIn)
		{
			transBlack.alpha = 1 - progress;
			loadingText.alpha = 1 - progress;
		}
		else
		{
			transBlack.alpha = progress;

			var textProgress:Float = FlxMath.bound((progress - 0.25) / 0.58, 0, 1);
			loadingText.y = FlxMath.lerp(textStartY, textTargetY, FlxEase.backOut(textProgress));
			loadingText.alpha = textProgress;
		}

		if (progress >= 1)
			finishTransition();
	}

	private function finishTransition():Void
	{
		if (finished)
			return;

		finished = true;
		close();
	}

	// Don't delete this
	override function close():Void
	{
		super.close();

		var callback:Void->Void = finishCallback;
		finishCallback = null;
		if (callback != null)
			callback();
	}
}
