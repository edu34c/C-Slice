package objects;

private typedef VSliceIconBopState =
{
	var icon:HealthIcon;
	var character:String;
	var frameWidth:Float;
	var frameHeight:Float;
	var baseSize:Float;
	var currentSize:Float;
	var kickSize:Float;
	var tweenFrom:Float;
	var elapsed:Float;
	var active:Bool;
	var firstFrame:Bool;
	var horizontal:Bool;
	var lastPixel:Int;
	var scaleRevision:Int;
	var lastScaleX:Float;
	var lastScaleY:Float;
}

class VSliceIconBop
{
	private static inline var BOP_SCALE:Float = 0.11;
	private static inline var MAX_DURATION:Float = 0.195;
	private static inline var DURATION_MULT:Float = 0.002;
	private static inline var SCALE_EPSILON:Float = 0.0001;

	private var player:VSliceIconBopState;
	private var opponent:VSliceIconBopState;
	private var bopDuration:Float = MAX_DURATION;

	public function new(iconP1:HealthIcon, iconP2:HealthIcon)
	{
		player = createState(iconP1);
		opponent = createState(iconP2);
	}

	public function beatHit(iconP1:HealthIcon, iconP2:HealthIcon, stepLength:Float):Void
	{
		syncState(player, iconP1);
		syncState(opponent, iconP2);

		var safeStepLength:Float = safeNumber(stepLength, 87.5);
		if (safeStepLength <= 0)
			safeStepLength = 87.5;

		bopDuration = Math.min(safeStepLength * DURATION_MULT, MAX_DURATION);
		if (!isValidNumber(bopDuration) || bopDuration < 0.001)
			bopDuration = 0.001;

		startBop(player);
		startBop(opponent);
	}

	public function update(iconP1:HealthIcon, iconP2:HealthIcon, elapsed:Float):Bool
	{
		syncState(player, iconP1);
		syncState(opponent, iconP2);

		var safeElapsed:Float = safeNumber(elapsed, 0);
		if (safeElapsed < 0)
			safeElapsed = 0;

		var resized:Bool = updateState(player, safeElapsed);
		if (updateState(opponent, safeElapsed))
			resized = true;

		return resized;
	}

	public function reset(iconP1:HealthIcon, iconP2:HealthIcon):Void
	{
		syncState(player, iconP1);
		syncState(opponent, iconP2);
		resetState(player);
		resetState(opponent);
	}

	private function createState(icon:HealthIcon):VSliceIconBopState
	{
		var frameWidth:Float = icon != null ? safeDimension(icon.frameWidth) : 150;
		var frameHeight:Float = icon != null ? safeDimension(icon.frameHeight) : 150;
		var baseSize:Float = Math.max(frameWidth, frameHeight);

		return {
			icon: icon,
			character: getCharacter(icon),
			frameWidth: frameWidth,
			frameHeight: frameHeight,
			baseSize: baseSize,
			currentSize: baseSize,
			kickSize: baseSize,
			tweenFrom: baseSize,
			elapsed: 0,
			active: false,
			firstFrame: false,
			horizontal: frameWidth > frameHeight,
			lastPixel: -1,
			scaleRevision: icon != null ? icon.scaleUpdateRevision : 0,
			lastScaleX: icon != null ? safeNumber(icon.scale.x, 1) : 1,
			lastScaleY: icon != null ? safeNumber(icon.scale.y, 1) : 1
		};
	}

	private function syncState(state:VSliceIconBopState, icon:HealthIcon):Void
	{
		var frameWidth:Float = icon != null ? safeDimension(icon.frameWidth) : 150;
		var frameHeight:Float = icon != null ? safeDimension(icon.frameHeight) : 150;
		var character:String = getCharacter(icon);

		if (state.icon != icon || state.character != character ||
			state.frameWidth != frameWidth || state.frameHeight != frameHeight)
		{
			state.icon = icon;
			state.character = character;
			state.frameWidth = frameWidth;
			state.frameHeight = frameHeight;
			state.baseSize = Math.max(frameWidth, frameHeight);
			state.horizontal = frameWidth > frameHeight;
			resetState(state);
		}
	}

	private function startBop(state:VSliceIconBopState):Void
	{
		if (state.icon == null)
			return;

		// Every beat starts from the base size so unfinished bops cannot stack.
		state.currentSize = state.baseSize;
		state.kickSize = state.baseSize + (state.baseSize * BOP_SCALE);
		state.tweenFrom = state.kickSize + (state.baseSize * BOP_SCALE);
		state.elapsed = 0;
		state.active = true;
		state.firstFrame = true;
	}

	private function updateState(state:VSliceIconBopState, frameElapsed:Float):Bool
	{
		var resized:Bool = syncExternalScale(state);
		if (!state.active || state.icon == null)
			return resized;

		if (state.firstFrame)
		{
			state.currentSize = state.kickSize;
			state.firstFrame = false;
		}
		else
		{
			state.elapsed += frameElapsed;
			var ratio:Float = state.elapsed / bopDuration;

			if (!isValidNumber(ratio))
				ratio = 1;

			if (ratio >= 1)
			{
				ratio = 1;
				state.active = false;
			}

			state.currentSize = safeNumber(
				state.tweenFrom + (state.baseSize - state.tweenFrom) * ratio,
				state.baseSize
			);
		}

		var pixelSize:Int = safePixelSize(state.currentSize, state.baseSize);
		if (pixelSize == state.lastPixel)
			return resized;

		applyIconSize(state, pixelSize);
		state.lastPixel = pixelSize;
		return true;
	}

	private function syncExternalScale(state:VSliceIconBopState):Bool
	{
		var icon:HealthIcon = state.icon;
		if (icon == null)
			return false;

		var scaleX:Float = icon.scale.x;
		var scaleY:Float = icon.scale.y;
		var validScale:Bool = isValidNumber(scaleX) && isValidNumber(scaleY) && scaleX > 0 && scaleY > 0;
		var revisionChanged:Bool = icon.scaleUpdateRevision != state.scaleRevision;
		var scaleChanged:Bool = !validScale ||
			Math.abs(scaleX - state.lastScaleX) > SCALE_EPSILON ||
			Math.abs(scaleY - state.lastScaleY) > SCALE_EPSILON;

		if (!revisionChanged && !scaleChanged)
			return false;

		state.scaleRevision = icon.scaleUpdateRevision;
		state.lastScaleX = safeNumber(scaleX, 1);
		state.lastScaleY = safeNumber(scaleY, 1);

		if (!validScale)
		{
			state.currentSize = state.baseSize;
			state.kickSize = state.baseSize;
			state.tweenFrom = state.baseSize;
			state.elapsed = 0;
			state.active = false;
			state.firstFrame = false;
			state.lastPixel = -1;
			applyIconSize(state, safePixelSize(state.baseSize, state.baseSize));
			return true;
		}

		var scaleFactor:Float = state.horizontal ? scaleX : scaleY;
		var targetSize:Float = state.baseSize * scaleFactor;
		if (!isValidNumber(targetSize) || targetSize < 1)
			targetSize = 1;

		var wasClamped:Bool = targetSize > 8192;
		if (wasClamped)
			targetSize = 8192;

		state.currentSize = targetSize;
		state.kickSize = targetSize;
		state.tweenFrom = targetSize;
		state.elapsed = 0;
		state.firstFrame = false;
		state.lastPixel = safePixelSize(targetSize, state.baseSize);
		state.active = state.lastPixel != safePixelSize(state.baseSize, state.baseSize);

		if (wasClamped)
		{
			applyIconSize(state, state.lastPixel);
			return true;
		}

		return false;
	}

	private function applyIconSize(state:VSliceIconBopState, pixelSize:Int):Void
	{
		if (state.icon == null)
			return;

		state.icon.nativeIconBopUpdating = true;
		if (state.horizontal)
			state.icon.setGraphicSize(pixelSize, 0);
		else
			state.icon.setGraphicSize(0, pixelSize);

		state.icon.updateHitbox();
		state.icon.nativeIconBopUpdating = false;
		captureScaleSnapshot(state);
	}

	private function resetState(state:VSliceIconBopState):Void
	{
		state.currentSize = state.baseSize;
		state.kickSize = state.baseSize;
		state.tweenFrom = state.baseSize;
		state.elapsed = 0;
		state.active = false;
		state.firstFrame = false;
		state.lastPixel = -1;

		if (state.icon != null)
		{
			state.icon.nativeIconBopUpdating = true;
			state.icon.scale.set(1, 1);
			state.icon.updateHitbox();
			state.icon.nativeIconBopUpdating = false;
			captureScaleSnapshot(state);
		}
	}

	private function captureScaleSnapshot(state:VSliceIconBopState):Void
	{
		if (state.icon == null)
			return;

		state.scaleRevision = state.icon.scaleUpdateRevision;
		state.lastScaleX = safeNumber(state.icon.scale.x, 1);
		state.lastScaleY = safeNumber(state.icon.scale.y, 1);
	}

	private static function getCharacter(icon:HealthIcon):String
	{
		return icon != null ? icon.getCharacter() : "";
	}

	private static function isValidNumber(value:Float):Bool
	{
		return value == value && value < 1e20 && value > -1e20;
	}

	private static function safeNumber(value:Float, fallback:Float):Float
	{
		return isValidNumber(value) ? value : fallback;
	}

	private static function safeDimension(value:Float):Float
	{
		if (!isValidNumber(value) || value <= 0)
			return 150;

		return Math.min(value, 4096);
	}

	private static function safePixelSize(value:Float, fallback:Float):Int
	{
		var pixelSize:Int = Std.int(safeNumber(value, fallback));
		if (pixelSize < 1)
			pixelSize = 1;
		else if (pixelSize > 8192)
			pixelSize = 8192;

		return pixelSize;
	}
}
