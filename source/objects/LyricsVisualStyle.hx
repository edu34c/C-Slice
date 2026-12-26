package objects;

import backend.CoolUtil;
import flixel.util.FlxSave;
import haxe.Json;
import StringTools;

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


	public function toDynamic():Dynamic
	{
		return {
			textColor: textColor,
			outlineColor: outlineColor,
			outlineSize: outlineSize,
			textOpacity: textOpacity,
			backgroundEnabled: backgroundEnabled,
			backgroundColor: backgroundColor,
			backgroundOpacity: backgroundOpacity,
			fontSize: fontSize,
			fontFile: fontFile,
			horizontalAlign: horizontalAlign,
			verticalAlign: verticalAlign,
			offsetX: offsetX,
			offsetY: offsetY,
			inAnimation: inAnimation,
			outAnimation: outAnimation,
			inDuration: inDuration,
			outDuration: outDuration
		};
	}

	/**
	 * Reads the optional root-level "visualStyle" object.
	 * Missing or invalid values inherit individually from the supplied fallback.
	 */
	public static function fromJson(rawJson:String, fallback:LyricsVisualStyle = null):LyricsVisualStyle
	{
		var base = fallback != null ? fallback.clone() : getGlobal();
		if (rawJson == null || StringTools.trim(rawJson).length == 0) return base;

		try
		{
			var document:Dynamic = Json.parse(rawJson);
			var rawStyle:Dynamic = Reflect.field(document, "visualStyle");
			return rawStyle == null ? base : fromDynamic(rawStyle, base);
		}
		catch (e:Dynamic)
		{
			trace("Lyrics visual style in JSON could not be read: " + Std.string(e));
			return base;
		}
	}

	public static function fromDynamic(raw:Dynamic, fallback:LyricsVisualStyle = null):LyricsVisualStyle
	{
		var result = fallback != null ? fallback.clone() : new LyricsVisualStyle();
		if (raw == null || !Reflect.isObject(raw)) return result;

		result.textColor = Std.int(readNumber(raw, "textColor", result.textColor));
		result.outlineColor = Std.int(readNumber(raw, "outlineColor", result.outlineColor));
		result.outlineSize = clamp(readNumber(raw, "outlineSize", result.outlineSize), 0, 8);
		result.textOpacity = clamp(readNumber(raw, "textOpacity", result.textOpacity), 0, 1);

		var backgroundEnabled:Dynamic = Reflect.field(raw, "backgroundEnabled");
		if (Reflect.hasField(raw, "backgroundEnabled") && Std.isOfType(backgroundEnabled, Bool))
			result.backgroundEnabled = backgroundEnabled;

		result.backgroundColor = Std.int(readNumber(raw, "backgroundColor", result.backgroundColor));
		result.backgroundOpacity = clamp(readNumber(raw, "backgroundOpacity", result.backgroundOpacity), 0, 1);
		result.fontSize = Std.int(clamp(readNumber(raw, "fontSize", result.fontSize), 12, 96));

		result.fontFile = readString(raw, "fontFile", result.fontFile);
		result.horizontalAlign = readEnum(raw, "horizontalAlign", result.horizontalAlign, ["LEFT", "CENTER", "RIGHT"]);
		result.verticalAlign = readEnum(raw, "verticalAlign", result.verticalAlign, ["TOP", "CENTER", "BOTTOM"]);
		result.offsetX = clamp(readNumber(raw, "offsetX", result.offsetX), -5000, 5000);
		result.offsetY = clamp(readNumber(raw, "offsetY", result.offsetY), -5000, 5000);
		result.inAnimation = readEnum(raw, "inAnimation", result.inAnimation, ["NONE", "FADE", "SLIDE LEFT", "SLIDE RIGHT", "SLIDE UP", "REVEAL"]);
		result.outAnimation = readEnum(raw, "outAnimation", result.outAnimation, ["NONE", "FADE", "SLIDE LEFT", "SLIDE RIGHT", "SLIDE DOWN", "REVEAL"]);
		result.inDuration = clamp(readNumber(raw, "inDuration", result.inDuration), 0.05, 1.5);
		result.outDuration = clamp(readNumber(raw, "outDuration", result.outDuration), 0.05, 1.5);
		return result;
	}

	static function readNumber(raw:Dynamic, field:String, fallback:Float):Float
	{
		if (!Reflect.hasField(raw, field)) return fallback;
		var value:Dynamic = Reflect.field(raw, field);
		if (value == null || Std.isOfType(value, Bool)) return fallback;
		var parsed = Std.parseFloat(Std.string(value));
		if (Math.isNaN(parsed) || parsed == Math.POSITIVE_INFINITY || parsed == Math.NEGATIVE_INFINITY) return fallback;
		return parsed;
	}

	static function readString(raw:Dynamic, field:String, fallback:String):String
	{
		if (!Reflect.hasField(raw, field)) return fallback;
		var value:Dynamic = Reflect.field(raw, field);
		return Std.isOfType(value, String) ? value : fallback;
	}

	static function readEnum(raw:Dynamic, field:String, fallback:String, allowed:Array<String>):String
	{
		var value = readString(raw, field, fallback);
		return allowed.indexOf(value) >= 0 ? value : fallback;
	}

	static function clamp(value:Float, minimum:Float, maximum:Float):Float
	{
		return Math.max(minimum, Math.min(maximum, value));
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
			saved.data.style = globalStyle.toDynamic();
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
