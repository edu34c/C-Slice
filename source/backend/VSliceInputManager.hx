package backend;

/**
 * Timestamped input queue used exclusively by the native V-Slice M gameplay path.
 * Timestamps use haxe.Timer.stamp() milliseconds and are compared only within
 * this process. Held counts allow multiple physical inputs on one lane.
 */
typedef VSliceInputEvent =
{
	var key:Int;
	var timestamp:Float;
	var pressed:Bool;
	var sequence:Int;
}

class VSliceInputManager
{
	private var queue:Array<VSliceInputEvent> = [];
	private var heldCounts:Array<Int> = [0, 0, 0, 0];
	private var nextSequence:Int = 0;

	public function new()
	{
	}

	public function enqueue(key:Int, timestamp:Float, pressed:Bool):Void
	{
		if (key < 0 || key >= heldCounts.length)
			return;

		queue.push({
			key: key,
			timestamp: timestamp,
			pressed: pressed,
			sequence: nextSequence++
		});
	}

	/**
	 * Returns all pending events in their original timestamp order.
	 * Sequence preserves callback order when two events share a timestamp.
	 */
	public function drain():Array<VSliceInputEvent>
	{
		if (queue.length == 0)
			return [];

		queue.sort(function(a:VSliceInputEvent, b:VSliceInputEvent):Int
		{
			if (a.timestamp < b.timestamp) return -1;
			if (a.timestamp > b.timestamp) return 1;
			return a.sequence - b.sequence;
		});

		var events:Array<VSliceInputEvent> = queue;
		queue = [];
		nextSequence = 0;
		return events;
	}

	public function registerPress(key:Int):Void
	{
		if (key >= 0 && key < heldCounts.length)
			heldCounts[key]++;
	}

	public function registerRelease(key:Int):Void
	{
		if (key >= 0 && key < heldCounts.length && heldCounts[key] > 0)
			heldCounts[key]--;
	}

	public function isHeld(key:Int):Bool
	{
		return key >= 0 && key < heldCounts.length && heldCounts[key] > 0;
	}

	public function clear():Void
	{
		queue = [];
		for (i in 0...heldCounts.length)
			heldCounts[i] = 0;
	}
}
