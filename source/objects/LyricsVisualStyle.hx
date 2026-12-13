package objects;

import backend.CoolUtil;
import flixel.util.FlxSave;

/** Single persistent visual style shared by every mod and song. */
class LyricsVisualStyle
{
	public var textColor:Int;
	public var outlineColor:Int;
	public var outlineSize:Float;
	public var textOpacity:Float;
	public var backgroundEnabled:Bool;
	public var backgroundColor:Int;
	public var backgroundOpacity:Float;
	public var fontSize:Int;
	public var fontFile:String;
	public var horizontalAlign:String;
	public var verticalAlign:String;
	public var offsetX:Float;
	public var offsetY:Float;
	public var inAnimation:String;
	public var outAnimation:String;
	public var inDuration:Float;
	public var outDuration:Float;

	static var saved:FlxSave;
	static var loaded:Bool = false;
	static var globalStyle:LyricsVisualStyle;

	public function new() resetValues();

	function resetValues():Void
	{
		textColor = 0xFFFFFFFF;
		outlineColor = 0xFF000000;
		outlineSize = 2;
		textOpacity = 1;
		backgroundEnabled = false;
		backgroundColor = 0xFF000000;
		backgroundOpacity = 0.55;
		fontSize = 28;
		fontFile = "";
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
		copy.textOpacity = textOpacity;
		copy.backgroundEnabled = backgroundEnabled;
		copy.backgroundColor = backgroundColor;
		copy.backgroundOpacity = backgroundOpacity;
		copy.fontSize = fontSize;
		copy.fontFile = fontFile;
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

	static function ensureLoaded():Void
	{
		if (loaded) return;
		loaded = true;
		globalStyle = new LyricsVisualStyle();
		try
		{
			saved = new FlxSave();
			saved.bind("lyrics_visual_style", CoolUtil.getSavePath());
			if (saved.data.style != null)
			{
				var raw:Dynamic = saved.data.style;
				for (field in Reflect.fields(globalStyle))
					if (Reflect.hasField(raw, field))
						Reflect.setField(globalStyle, field, Reflect.field(raw, field));
			}
		}
		catch (e:Dynamic)
		{
			trace("Lyrics visual style could not be loaded: " + Std.string(e));
			globalStyle = new LyricsVisualStyle();
		}
		if (globalStyle.fontFile == null) globalStyle.fontFile = "";
		globalStyle.outlineSize = Math.max(0, Math.min(8, globalStyle.outlineSize));
		globalStyle.textOpacity = Math.max(0, Math.min(1, globalStyle.textOpacity));
		globalStyle.backgroundOpacity = Math.max(0, Math.min(1, globalStyle.backgroundOpacity));
		globalStyle.fontSize = Std.int(Math.max(12, Math.min(96, globalStyle.fontSize)));
	}

	public static function getGlobal():LyricsVisualStyle
	{
		ensureLoaded();
		return globalStyle.clone();
	}

	public static function saveGlobal(style:LyricsVisualStyle):Bool
	{
		if (style == null) return false;
		ensureLoaded();
		try
		{
			globalStyle = style.clone();
			if (saved == null) saved = new FlxSave();
			saved.bind("lyrics_visual_style", CoolUtil.getSavePath());
			saved.data.style = {
				textColor: globalStyle.textColor, outlineColor: globalStyle.outlineColor,
				outlineSize: globalStyle.outlineSize, textOpacity: globalStyle.textOpacity,
				backgroundEnabled: globalStyle.backgroundEnabled, backgroundColor: globalStyle.backgroundColor,
				backgroundOpacity: globalStyle.backgroundOpacity, fontSize: globalStyle.fontSize,
				fontFile: globalStyle.fontFile, horizontalAlign: globalStyle.horizontalAlign,
				verticalAlign: globalStyle.verticalAlign, offsetX: globalStyle.offsetX,
				offsetY: globalStyle.offsetY, inAnimation: globalStyle.inAnimation,
				outAnimation: globalStyle.outAnimation, inDuration: globalStyle.inDuration,
				outDuration: globalStyle.outDuration
			};
			return saved.flush();
		}
		catch (e:Dynamic)
		{
			trace("Lyrics visual style could not be saved: " + Std.string(e));
			return false;
		}
	}

	// Kept as compatibility wrappers: the mod argument is intentionally ignored.
	public static function getForMod(modDirectory:String):LyricsVisualStyle return getGlobal();
	public static function setForMod(modDirectory:String, style:LyricsVisualStyle):Void
	{
		// Editor drafts stay local until SAVE CHANGES is pressed.
	}
	public static function resetForMod(modDirectory:String):LyricsVisualStyle return new LyricsVisualStyle();
}
