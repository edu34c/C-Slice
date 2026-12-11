package mobile.objects;

import openfl.display.BitmapData;
import openfl.display.Shape;
import flixel.util.FlxSignal.FlxTypedSignal;
import flixel.graphics.FlxGraphic;
import objects.StrumNote;
import flixel.util.FlxSignal.FlxTypedSignal;
import openfl.geom.Matrix;

/**
 * A zone with 4 hint's (A hitbox).
 * It's really easy to customize the layout.
 *
 * @author: Karim Akra and Lily Ross (mcagabe19)
 */
class Hitbox extends MobileInputManager
{
	final offsetFir:Int = (ClientPrefs.data.hitbox2 ? Std.int(FlxG.height / 4) * 3 : 0);
	final offsetSec:Int = (ClientPrefs.data.hitbox2 ? 0 : Std.int(FlxG.height / 4));

	public var buttonLeft:TouchButton = new TouchButton(0, 0, [MobileInputID.HITBOX_LEFT, MobileInputID.NOTE_LEFT]);
	public var buttonDown:TouchButton = new TouchButton(0, 0, [MobileInputID.HITBOX_DOWN, MobileInputID.NOTE_DOWN]);
	public var buttonUp:TouchButton = new TouchButton(0, 0, [MobileInputID.HITBOX_UP, MobileInputID.NOTE_UP]);
	public var buttonRight:TouchButton = new TouchButton(0, 0, [MobileInputID.HITBOX_RIGHT, MobileInputID.NOTE_RIGHT]);
	public var buttonExtra:TouchButton = new TouchButton(0, 0, [MobileInputID.EXTRA_1]);
	public var buttonExtra2:TouchButton = new TouchButton(0, 0, [MobileInputID.EXTRA_2]);

	public var instance:MobileInputManager;
	public var onButtonDown:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();
	public var onButtonUp:FlxTypedSignal<TouchButton->Void> = new FlxTypedSignal<TouchButton->Void>();

	var storedButtonsIDs:Map<String, Array<MobileInputID>> = new Map<String, Array<MobileInputID>>();
	var hitboxType:HitboxType;
	private var vSliceLayoutApplied:Bool = false;
	private var hideHitboxVisuals:Bool = false;

	/**
	 * Create the zone.
	 */
	public function new(?extraMode:ExtraActions = NONE, colorMap:Array<FlxColor>, forceHidden:Bool = false)
	{
		super();
		// Do not overwrite ClientPrefs.data.hitboxType: it remains the user's last selected design.
		hideHitboxVisuals = forceHidden || ClientPrefs.data.hitboxType == "Hidden";
		if (hideHitboxVisuals)
			hitboxType = NONE;
		else
		{
			hitboxType = switch (ClientPrefs.data.hitboxType)
			{
				case "Gradient": GRADIENT;
				case "No Gradient": NO_GRADIENT;
				case "No Gradient (Old)": NO_GRADIENT_OLD;
				case "Bars only": BARS_ONLY;
				default: BARS_ONLY;
			};
		}

		for (button in Reflect.fields(this))
		{
			var field = Reflect.field(this, button);
			if (Std.isOfType(field, TouchButton))
				storedButtonsIDs.set(button, Reflect.getProperty(field, 'IDs'));
		}

		final HITBOX_NOTE_SIZE = FlxG.width / 4;
		switch (extraMode)
		{
			case NONE:
				add(buttonLeft = createHint(0, 0, HITBOX_NOTE_SIZE, FlxG.height, colorMap[0]));
				add(buttonDown = createHint(HITBOX_NOTE_SIZE, 0, HITBOX_NOTE_SIZE, FlxG.height, colorMap[1]));
				add(buttonUp = createHint(HITBOX_NOTE_SIZE * 2, 0, HITBOX_NOTE_SIZE, FlxG.height, colorMap[2]));
				add(buttonRight = createHint(HITBOX_NOTE_SIZE * 3, 0, HITBOX_NOTE_SIZE, FlxG.height, colorMap[3]));
			case SINGLE:
				add(buttonLeft = createHint(0, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[0]));
				add(buttonDown = createHint(HITBOX_NOTE_SIZE, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[1]));
				add(buttonUp = createHint(FlxG.width / 2, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[2]));
				add(buttonRight = createHint(HITBOX_NOTE_SIZE * 3, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[3]));
				add(buttonExtra = createHint(0, offsetFir, FlxG.width, Std.int(FlxG.height / 4), colorMap[4]));
			case DOUBLE:
				add(buttonLeft = createHint(0, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[0]));
				add(buttonDown = createHint(HITBOX_NOTE_SIZE, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[1]));
				add(buttonUp = createHint(FlxG.width / 2, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[2]));
				add(buttonRight = createHint(HITBOX_NOTE_SIZE * 3, offsetSec, HITBOX_NOTE_SIZE, Std.int(FlxG.height / 4) * 3, colorMap[3]));
				add(buttonExtra2 = createHint(Std.int(FlxG.width / 2), offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height / 4), colorMap[5]));
				add(buttonExtra = createHint(0, offsetFir, Std.int(FlxG.width / 2), Std.int(FlxG.height / 4), colorMap[4]));
			case ARROWS: // This is a special case
				final SCREEN_MIDDLE = FlxG.width/2;
				final ARROW_HITBOX_SIZE = 270;
				final ARROW_DISTANCE = 220;
				final ARROW_SPREAD = 30;

				add(buttonLeft = createHint(SCREEN_MIDDLE-(ARROW_DISTANCE*1.5)-(ARROW_HITBOX_SIZE/2) - ARROW_SPREAD, 0, ARROW_HITBOX_SIZE, FlxG.height, colorMap[0]));
				add(buttonDown = createHint(SCREEN_MIDDLE-(ARROW_DISTANCE*0.5)-(ARROW_HITBOX_SIZE/2)-ARROW_SPREAD, 0, ARROW_HITBOX_SIZE, FlxG.height, colorMap[1]));
				add(buttonUp = createHint(SCREEN_MIDDLE+(ARROW_DISTANCE*0.5)-(ARROW_HITBOX_SIZE/2)+ARROW_SPREAD, 0, ARROW_HITBOX_SIZE, FlxG.height, colorMap[2]));
				add(buttonRight = createHint(SCREEN_MIDDLE+(ARROW_DISTANCE*1.5)-(ARROW_HITBOX_SIZE/2)+ARROW_SPREAD, 0, ARROW_HITBOX_SIZE, FlxG.height, colorMap[3]));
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
	 * Align V-Slice M touch columns with the player receptors without relying on
	 * the ARROWS, Middlescroll, or Downscroll preferences.
	 */
	public function applyVSliceStrumLayout(strums:Array<StrumNote>):Void
	{
		// Receptors keep a fixed touch geometry. Do not rebuild it during confirm
		// animations, whose atlas frames may have different visible bounds.
		if (vSliceLayoutApplied || strums == null || strums.length < 4)
			return;

		var screenHeight:Int = FlxG.height;
		var laneHeight:Int = Std.int(Math.max(1, Math.floor(screenHeight * 0.035)));

		for (i in 0...4)
		{
			var hint:TouchButton = switch (i)
			{
				case 0: buttonLeft;
				case 1: buttonDown;
				case 2: buttonUp;
				default: buttonRight;
			};
			var strum:StrumNote = strums[i];
			if (hint == null || strum == null || strum.frameWidth <= 0)
				return;

			// Capture the static receptor's dimensions once; animation frames must
			// never make the touch column wider or narrower when a note is hit.
			var receptorWidth:Float = strum.frameWidth * strum.scale.x;
			var zoneWidth:Int = Std.int(Math.max(1, Math.round(receptorWidth * 2)));

			if (hint.scale.x != 1 || hint.scale.y != 1)
			{
				hint.scale.set(1, 1);
				hint.updateHitbox();
			}
			hint.loadGraphic(createHintGraphic(zoneWidth, screenHeight, hitboxType));
			hint.updateHitbox();

			if (hint.label != null)
			{
				hint.label.scale.set(1, 1);
				hint.label.loadGraphic(createHintGraphic(zoneWidth, laneHeight, hitboxType, true));
				hint.label.updateHitbox();
				hint.label.offset.y = ClientPrefs.data.hitbox2
					? -(hint.height - hint.label.height) * 0.5
					: (hint.height - hint.label.height) * 0.5;
			}

			// Match the center of the static receptor, with a full-height touch column.
			hint.x = strum.x + (receptorWidth - hint.width) * 0.5;
			hint.y = 0;
			if (hint.label != null)
			{
				hint.label.x = hint.x + (hint.width - hint.label.width) * 0.5;
				hint.label.y = (hint.height - hint.label.height) * 0.5;
			}
		}

		vSliceLayoutApplied = true;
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

	private function createHint(X:Float, Y:Float, Width:Float, Height:Float, Color:Int = 0xFFFFFF):TouchButton
	{
		var hint = new TouchButton(X, Y);
		hint.statusAlphas = [];
		hint.statusIndicatorType = NONE;
		hint.loadGraphic(createHintGraphic(Width, Height,hitboxType));

		hint.label = new FlxSprite();
		hint.labelStatusDiff = !hideHitboxVisuals ? ClientPrefs.data.controlsAlpha : 0.00001;
		hint.label.loadGraphic(createHintGraphic(Width, Math.floor(Height * 0.035),hitboxType, true));
		if (ClientPrefs.data.hitbox2)
			hint.label.offset.y -= (hint.height - hint.label.height) / 2;
		else
			hint.label.offset.y += (hint.height - hint.label.height) / 2;

		if (!hideHitboxVisuals)
		{
			var hintTween:FlxTween = null;
			var hintLaneTween:FlxTween = null;

			hint.onDown.callback = function()
			{
				onButtonDown.dispatch(hint);

				if (hintTween != null)
					hintTween.cancel();

				if (hintLaneTween != null)
					hintLaneTween.cancel();

				hintTween = FlxTween.tween(hint, {alpha: ClientPrefs.data.controlsAlpha}, ClientPrefs.data.controlsAlpha / 100, {
					ease: FlxEase.circInOut,
					onComplete: (twn:FlxTween) -> hintTween = null
				});

				hintLaneTween = FlxTween.tween(hint.label, {alpha: 0.00001}, ClientPrefs.data.controlsAlpha / 10, {
					ease: FlxEase.circInOut,
					onComplete: (twn:FlxTween) -> hintTween = null
				});
			}

			hint.onOut.callback = hint.onUp.callback = function()
			{
				onButtonUp.dispatch(hint);

				if (hintTween != null)
					hintTween.cancel();

				if (hintLaneTween != null)
					hintLaneTween.cancel();

				hintTween = FlxTween.tween(hint, {alpha: 0.00001}, ClientPrefs.data.controlsAlpha / 10, {
					ease: FlxEase.circInOut,
					onComplete: (twn:FlxTween) -> hintTween = null
				});

				hintLaneTween = FlxTween.tween(hint.label, {alpha: ClientPrefs.data.controlsAlpha}, ClientPrefs.data.controlsAlpha / 100, {
					ease: FlxEase.circInOut,
					onComplete: (twn:FlxTween) -> hintTween = null
				});
			}
		}
		else
		{
			hint.onDown.callback = () -> onButtonDown.dispatch(hint);
			hint.onOut.callback = hint.onUp.callback = () -> onButtonUp.dispatch(hint);
		}

		hint.immovable = hint.multiTouch = true;
		hint.solid = hint.moves = false;
		hint.alpha = 0.00001;
		hint.label.alpha = (!hideHitboxVisuals && hitboxType != NONE) ? ClientPrefs.data.controlsAlpha : 0.00001;
		hint.canChangeLabelAlpha = false;
		hint.label.antialiasing = hint.antialiasing = ClientPrefs.data.antialiasing;
		hint.color = Color;
		#if FLX_DEBUG
		hint.ignoreDrawDebug = true;
		#end
		return hint;
	}

	function createHintGraphic(Width:Float, Height:Float, type:HitboxType, ?isLane:Bool = false):FlxGraphic
	{
		var shape:Shape = new Shape();
		shape.graphics.beginFill(0xFFFFFF);
		switch (hitboxType)
		{
			case NO_GRADIENT:
				var matrix:Matrix = new Matrix();
				matrix.createGradientBox(Width, Height, 0, 0, 0);

				if (isLane)
					shape.graphics.beginFill(0xFFFFFF);
				else
					shape.graphics.beginGradientFill(RADIAL, [0xFFFFFF, 0xFFFFFF], [0, 1], [60, 255], matrix, PAD, RGB, 0);
				shape.graphics.drawRect(0, 0, Width, Height);
				shape.graphics.endFill();
			case NO_GRADIENT_OLD:
				shape.graphics.lineStyle(10, 0xFFFFFF, 1);
				shape.graphics.drawRect(0, 0, Width, Height);
				shape.graphics.endFill();

			case GRADIENT:
				shape.graphics.lineStyle(3, 0xFFFFFF, 1);
				shape.graphics.drawRect(0, 0, Width, Height);
				shape.graphics.lineStyle(0, 0, 0);
				shape.graphics.drawRect(3, 3, Width - 6, Height - 6);
				shape.graphics.endFill();
				if (isLane)
					shape.graphics.beginFill(0xFFFFFF);
				else
					shape.graphics.beginGradientFill(RADIAL, [0xFFFFFF, FlxColor.TRANSPARENT], [1, 0], [0, 255], null, null, null, 0.5);
				shape.graphics.drawRect(3, 3, Width - 6, Height - 6);
				shape.graphics.endFill();
			case BARS_ONLY:
				if (isLane)
				{
					shape.graphics.lineStyle(10, 0xFFFFFF, 1);
					shape.graphics.drawRect(0, 0, Width, Height);
					shape.graphics.endFill();
				}
			default:
				
		}
		var bitmap:BitmapData = new BitmapData(Std.int(Width), Std.int(Height), true, 0);
		bitmap.draw(shape);

		return FlxG.bitmap.add(bitmap);
	}
}

enum HitboxType
{
	SOLID;
	GRADIENT;
	NO_GRADIENT;
	NO_GRADIENT_OLD;
	BARS_ONLY;
	NONE;
}
