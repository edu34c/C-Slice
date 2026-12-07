package substates;

import flixel.FlxSubState;
import flixel.FlxSprite;
import states.PlayState;

class ResumeCountdownSubState extends FlxSubState
{
	private var playState:PlayState;
	private var countdownStep:Int = 0;
	private var stepElapsed:Float = 0;
	private var currentSprite:FlxSprite;
	private var spriteElapsed:Float = 0;
	private var completed:Bool = false;

	public function new()
	{
		super();
		playState = PlayState.instance;
	}

	override function create():Void
	{
		super.create();

		if (playState == null || PlayState.instance != playState || !playState.resumeCountdownRunning)
		{
			finishCountdown();
			return;
		}

		if (playState.camHUD != null)
			cameras = [playState.camHUD];

		playTick(0);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (completed)
			return;

		if (playState == null || PlayState.instance != playState || !playState.resumeCountdownRunning)
		{
			finishCountdown();
			return;
		}

		var safeElapsed:Float = Math.max(0, elapsed);

		if (currentSprite != null)
		{
			spriteElapsed += safeElapsed;
			currentSprite.alpha = Math.max(0, 1 - spriteElapsed);
			if (spriteElapsed >= 1)
				clearCurrentSprite();
		}

		stepElapsed += safeElapsed;
		while (stepElapsed >= 1 && !completed)
		{
			stepElapsed -= 1;
			countdownStep++;

			if (countdownStep >= 4)
				finishCountdown();
			else
				playTick(countdownStep);
		}
	}

	private function playTick(step:Int):Void
	{
		var suffix:String = playState.introSoundsSuffix;
		var soundName:String = switch (step)
		{
			case 0: 'intro3' + suffix;
			case 1: 'intro2' + suffix;
			case 2: 'intro1' + suffix;
			default: 'introGo' + suffix;
		};

		try
		{
			FlxG.sound.play(Paths.sound(soundName), 0.6);
		}
		catch (e:Dynamic)
		{
			trace('Resume countdown sound unavailable: ' + soundName);
		}

		if (step == 0)
			return;

		var imageName:String = switch (PlayState.stageUI)
		{
			case "pixel": 'pixelUI/' + (step == 1 ? 'ready-pixel' : step == 2 ? 'set-pixel' : 'date-pixel');
			case "normal": (step == 1 ? 'ready' : step == 2 ? 'set' : 'go');
			default: PlayState.stageUI + 'UI/' + (step == 1 ? 'ready' : step == 2 ? 'set' : 'go');
		};

		try
		{
			clearCurrentSprite();

			var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(imageName));
			spr.scrollFactor.set();
			spr.updateHitbox();

			if (PlayState.isPixelStage)
				spr.setGraphicSize(Std.int(spr.width * PlayState.daPixelZoom));

			spr.screenCenter();
			spr.antialiasing = ClientPrefs.data.antialiasing && !PlayState.isPixelStage;
			if (playState.camHUD != null)
				spr.cameras = [playState.camHUD];

			add(spr);
			currentSprite = spr;
			spriteElapsed = 0;
		}
		catch (e:Dynamic)
		{
			trace('Resume countdown image unavailable: ' + imageName);
		}
	}

	private function clearCurrentSprite():Void
	{
		if (currentSprite == null)
			return;

		remove(currentSprite, true);
		currentSprite.destroy();
		currentSprite = null;
		spriteElapsed = 0;
	}

	private function finishCountdown():Void
	{
		if (completed)
			return;

		completed = true;
		clearCurrentSprite();
		close();
	}

	override function destroy():Void
	{
		clearCurrentSprite();
		super.destroy();
	}
}
