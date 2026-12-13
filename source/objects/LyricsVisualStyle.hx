package objects;

/**
 * Runtime visual profile for the native lyrics renderer.
 * Profiles are keyed by mod for the current application session.
 * Persistent preset saving is intentionally handled by a later editor pass.
 */
class LyricsVisualStyle
{
	public var textColor:Int;
	public var outlineColor:Int;
	public var outlineSize:Float;
	public var fontSize:Int;
	public var horizontalAlign:String;
	public var verticalAlign:String;
	public var offsetX:Float;
	public var offsetY:Float;
	public var inAnimation:String;
	public var outAnimation:String;
	public var inDuration:Float;
	public var outDuration:Float;

	private static var profiles:Map<String, LyricsVisualStyle> = new Map<String, LyricsVisualStyle>();

	public function new()
	{
		resetValues();
	}

	function resetValues():Void
	{
		textColor = 0xFFFFFFFF;
		outlineColor = 0xFF000000;
		outlineSize = 2;
		fontSize = 28;
		horizontalAlign = "CENTER";
		verticalAlign = "BOTTOM";
		offsetX = 0;
		offsetY = 0;
		inAnimation = "NONE";
		outAnimation = "NONE";
		inDuration = 0.30;
		outDuration = 0.25;
	}

	public function clone():LyricsVisualStyle
	{
		var copy = new LyricsVisualStyle();
		copy.textColor = textColor;
		copy.outlineColor = outlineColor;
		copy.outlineSize = outlineSize;
		copy.fontSize = fontSize;
		copy.horizontalAlign = horizontalAlign;
		copy.verticalAlign = verticalAlign;
		copy.offsetX = offsetX;
		copy.offsetY = offsetY;
		copy.inAnimation = inAnimation;
		copy.outAnimation = outAnimation;
		copy.inDuration = inDuration;
		copy.outDuration = outDuration;
		return copy;
	}

	static function keyForMod(modDirectory:String):String
	{
		return modDirectory == null || modDirectory.length == 0 ? "__default__" : modDirectory;
	}

	public static function getForMod(modDirectory:String):LyricsVisualStyle
	{
		var key = keyForMod(modDirectory);
		if (!profiles.exists(key))
			profiles.set(key, new LyricsVisualStyle());
		return profiles.get(key).clone();
	}

	public static function setForMod(modDirectory:String, style:LyricsVisualStyle):Void
	{
		if (style == null) return;
		profiles.set(keyForMod(modDirectory), style.clone());
	}

	public static function resetForMod(modDirectory:String):LyricsVisualStyle
	{
		var fresh = new LyricsVisualStyle();
		profiles.set(keyForMod(modDirectory), fresh.clone());
		return fresh;
	}
}
