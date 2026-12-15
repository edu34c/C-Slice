package objects;

import backend.Conductor;
import backend.Mods;
import backend.Paths;
import flixel.FlxG;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.Json;
import mikolka.funkin.custom.NativeFileSystem;
import StringTools;

typedef RuntimeLyricsEntry = {
	var time:Int;
	var text:String;
}

/**
 * Native lyrics renderer shared by gameplay and the visual editor preview.
 * Gameplay uses Conductor time; the editor can feed the same renderer an audio preview clock.
 */
class LyricsDisplay extends FlxText
{
	var entries:Array<RuntimeLyricsEntry>;
	var currentIndex:Int = -1;
	var lastPosition:Float = -1;
	var activeText:String = "";
	var previewClock:Bool = false;
	var previewTime:Float = 0;
	var finalLineDuration:Float = 1.0;

	var style:LyricsVisualStyle;
	var subtitleBackground:FlxSprite;
	var baseX:Float = 0;
	var baseY:Float = 0;
	var previewBoundsSet:Bool = false;
	var previewX:Float = 0;
	var previewY:Float = 0;
	var previewWidth:Float = 0;
	var previewHeight:Float = 0;

	public static function create(songName:String, hudCamera:FlxCamera):LyricsDisplay
	{
		if (songName == null || songName.length == 0) return null;

		var formattedSong = Paths.formatToSongPath(songName);
		var lyricsPath = Paths.getPath('data/$formattedSong/lyrics.json');
		if (lyricsPath == null || !NativeFileSystem.exists(lyricsPath)) return null;

		var loaded:Array<RuntimeLyricsEntry> = null;
		try
		{
			loaded = readEntries(NativeFileSystem.getContent(lyricsPath));
		}
		catch (e:Dynamic)
		{
			trace('Lyrics file could not be read for "' + songName + '": ' + Std.string(e));
			return null;
		}
		if (loaded == null || loaded.length == 0) return null;

		return new LyricsDisplay(loaded, hudCamera, LyricsVisualStyle.getForMod(Mods.currentModDirectory), false);
	}

	/**
	 * Creates a preview instance from entries already loaded by the Visual Editor.
	 * The renderer and animation code are identical to the one used in PlayState.
	 */
	public static function createPreview(source:Array<RuntimeLyricsEntry>, previewCamera:FlxCamera, visualStyle:LyricsVisualStyle):LyricsDisplay
	{
		if (source == null || source.length == 0) return null;
		var copy:Array<RuntimeLyricsEntry> = [];
		for (entry in source)
			if (entry != null)
				copy.push({time: entry.time, text: entry.text});
		if (copy.length == 0) return null;
		return new LyricsDisplay(copy, previewCamera, visualStyle, true);
	}

	public static function readEntries(raw:String):Array<RuntimeLyricsEntry>
	{
		if (raw == null || StringTools.trim(raw).length == 0) return null;
		var loaded:Array<RuntimeLyricsEntry> = [];
		try
		{
			var parsed:Dynamic = Json.parse(raw);
			var rawLines:Dynamic = Reflect.field(parsed, "lyrics");
			if (!Std.isOfType(rawLines, Array)) return null;

			for (item in (cast rawLines:Array<Dynamic>))
			{
				if (item == null) continue;
				var rawTime:Dynamic = Reflect.field(item, "time");
				var rawText:Dynamic = Reflect.field(item, "text");
				if (rawTime == null || rawText == null) continue;

				var timeValue = Std.parseFloat(Std.string(rawTime));
				var lineText = Std.string(rawText);
				if (Math.isNaN(timeValue) || timeValue < 0 || StringTools.trim(lineText).length == 0) continue;
				loaded.push({time: Std.int(timeValue), text: lineText});
			}
		}
		catch (e:Dynamic)
		{
			trace("Lyrics JSON could not be parsed: " + Std.string(e));
			return null;
		}

		loaded.sort(function(a:RuntimeLyricsEntry, b:RuntimeLyricsEntry)
		{
			if (a.time < b.time) return -1;
			if (a.time > b.time) return 1;
			return 0;
		});
		return loaded;
	}

	private function new(source:Array<RuntimeLyricsEntry>, hudCamera:FlxCamera, visualStyle:LyricsVisualStyle, usePreviewClock:Bool)
	{
		super(FlxG.width * 0.05, FlxG.height * 0.77, FlxG.width * 0.9, "", 28);
		entries = source;
		finalLineDuration = estimateFinalLineDuration();
		subtitleBackground = new FlxSprite();
		subtitleBackground.makeGraphic(1, 1, 0xFF000000);
		subtitleBackground.scrollFactor.set();
		subtitleBackground.visible = false;
		previewClock = usePreviewClock;
		setStyle(visualStyle);
		scrollFactor.set();
		if (hudCamera != null) cameras = [hudCamera];
		subtitleBackground.cameras = cameras;
		antialiasing = true;
		visible = false;
	}

	public function setStyle(visualStyle:LyricsVisualStyle):Void
	{
		if (visualStyle == null) return;
		style = visualStyle.clone();

		var alignment = CENTER;
		switch (style.horizontalAlign)
		{
			case "LEFT": alignment = LEFT;
			case "RIGHT": alignment = RIGHT;
			default: alignment = CENTER;
		}

		var fontPath = style.fontFile != null && style.fontFile.length > 0 ? mikolka.funkin.custom.NativeFileSystem.getPathLike(style.fontFile) : null;
		if (fontPath == null) fontPath = Paths.font("vcr.ttf");
		setFormat(fontPath, Std.int(Math.max(12, Math.min(96, style.fontSize))), style.textColor, alignment);
		antialiasing = true;
		borderColor = style.outlineColor;
		borderSize = Math.max(0, Math.min(8, style.outlineSize));
		borderStyle = borderSize > 0 ? OUTLINE_FAST : NONE;
		if (subtitleBackground != null)
		{
			subtitleBackground.makeGraphic(1, 1, style.backgroundColor | 0xFF000000);
			subtitleBackground.visible = false;
		}
		applyLayout();
	}

	public function setPreviewBounds(x:Float, y:Float, width:Float, height:Float):Void
	{
		previewBoundsSet = true;
		previewX = x;
		previewY = y;
		previewWidth = Math.max(1, width);
		previewHeight = Math.max(1, height);
		applyLayout();
	}

	public function setPreviewTime(milliseconds:Float):Void
	{
		previewTime = Math.max(0, milliseconds);
	}

	/** Estimates the final phrase's visible duration because lyrics.json stores start times only. */
	function estimateFinalLineDuration():Float
	{
		if (entries == null || entries.length == 0) return 1.0;

		var rateTotal:Float = 0;
		var rateSamples:Int = 0;
		var sampleStart:Int = Std.int(Math.max(0, entries.length - 5));
		var sampleEnd:Int = entries.length - 1;
		for (i in sampleStart...sampleEnd)
		{
			var interval:Float = (entries[i + 1].time - entries[i].time) / 1000;
			var characterCount:Int = StringTools.trim(entries[i].text).length;
			if (interval <= 0 || characterCount <= 0) continue;

			var rate:Float = characterCount / interval;
			rateTotal += Math.max(2.5, Math.min(16.0, rate));
			rateSamples++;
		}

		var finalCharacters:Int = StringTools.trim(entries[entries.length - 1].text).length;
		var averageRate:Float = rateSamples > 0 ? rateTotal / rateSamples : 6.5;
		var estimate:Float = finalCharacters / Math.max(2.5, averageRate) + 0.25;
		return Math.max(0.9, Math.min(7.0, estimate));
	}

	function applyLayout():Void
	{
		var areaX = previewBoundsSet ? previewX : 0;
		var areaY = previewBoundsSet ? previewY : 0;
		var areaWidth = previewBoundsSet ? previewWidth : FlxG.width;
		var areaHeight = previewBoundsSet ? previewHeight : FlxG.height;
		var textWidth = Math.min(FlxG.width * 0.9, areaWidth * 0.92);

		baseX = areaX + (areaWidth - textWidth) * 0.5 + style.offsetX;
		switch (style.verticalAlign)
		{
			case "TOP": baseY = areaY + areaHeight * 0.18 + style.offsetY;
			case "CENTER": baseY = areaY + areaHeight * 0.45 + style.offsetY;
			default: baseY = areaY + areaHeight * 0.77 + style.offsetY;
		}
		x = baseX;
		y = baseY;
	}

	function updateSubtitleBackground(renderAlpha:Float):Void
	{
		if (subtitleBackground == null || style == null || !style.backgroundEnabled || !visible || style.backgroundOpacity <= 0)
		{
			if (subtitleBackground != null) subtitleBackground.visible = false;
			return;
		}

		var contentWidth = Math.max(1, textField.textWidth);
		var contentHeight = Math.max(style.fontSize, textField.textHeight);
		var contentX = x;
		switch (style.horizontalAlign)
		{
			case "LEFT": contentX += 0;
			case "RIGHT": contentX += Math.max(0, width - contentWidth);
			default: contentX += Math.max(0, (width - contentWidth) * 0.5);
		}
		var contentY = y + Math.max(0, (height - contentHeight) * 0.5);
		var padX = Math.max(8, style.fontSize * 0.32);
		var padY = Math.max(4, style.fontSize * 0.16);
		var bgWidth = Std.int(Math.ceil(contentWidth + padX * 2));
		var bgHeight = Std.int(Math.ceil(contentHeight + padY * 2));

		subtitleBackground.setPosition(contentX - padX, contentY - padY);
		subtitleBackground.setGraphicSize(bgWidth, bgHeight);
		subtitleBackground.updateHitbox();
		subtitleBackground.alpha = Math.max(0, Math.min(1, style.backgroundOpacity)) * renderAlpha;
		subtitleBackground.cameras = cameras;
		subtitleBackground.scrollFactor.set(scrollFactor.x, scrollFactor.y);
		subtitleBackground.visible = bgWidth > 0 && bgHeight > 0 && subtitleBackground.alpha > 0.001;
	}

	/**
	 * Advances to the active lyric and applies independent in/out animations.
	 * The out animation begins shortly before the next timestamp, so the next line
	 * can enter on its exact timestamp without delaying the lyric data.
	 */
	function renderAt(songTime:Float):Void
	{
		if (currentIndex < 0 || currentIndex >= entries.length)
		{
			activeText = "";
			text = "";
			visible = false;
			if (subtitleBackground != null) subtitleBackground.visible = false;
			alpha = 0.96;
			x = baseX;
			y = baseY;
			return;
		}

		var current = entries[currentIndex];
		if (activeText != current.text)
			activeText = current.text;

		var shownText = activeText;
		var shownCount = activeText.length;
		var songSeconds = songTime / 1000;
		var currentSeconds = current.time / 1000;
		var inDuration = Math.max(0.01, style.inDuration);
		var inProgress = Math.max(0, Math.min(1, (songSeconds - currentSeconds) / inDuration));
		var renderAlpha:Float = 0.96;
		var renderX:Float = baseX;
		var renderY:Float = baseY;

		switch (style.inAnimation)
		{
			case "FADE":
				renderAlpha *= inProgress;
			case "SLIDE LEFT":
				renderX -= 54 * (1 - inProgress);
			case "SLIDE RIGHT":
				renderX += 54 * (1 - inProgress);
			case "SLIDE UP":
				renderY += 34 * (1 - inProgress);
			case "REVEAL":
				shownCount = Std.int(Math.ceil(activeText.length * inProgress));
			default:
		}

		var outDuration = Math.max(0.01, style.outDuration);
		if (currentIndex + 1 < entries.length && style.outAnimation != "NONE")
		{
			var nextTime = entries[currentIndex + 1].time / 1000;
			var outStart = Math.max(currentSeconds, nextTime - outDuration);
			if (songSeconds >= outStart)
			{
				var outProgress = Math.max(0, Math.min(1, (songSeconds - outStart) / Math.max(0.01, nextTime - outStart)));
				switch (style.outAnimation)
				{
					case "FADE":
						renderAlpha *= (1 - outProgress);
					case "SLIDE LEFT":
						renderX -= 54 * outProgress;
					case "SLIDE RIGHT":
						renderX += 54 * outProgress;
					case "SLIDE DOWN":
						renderY += 34 * outProgress;
					case "REVEAL":
						shownCount = Std.int(Math.min(shownCount, Math.ceil(activeText.length * (1 - outProgress))));
					default:
				}
			}
		}
		else if (currentIndex == entries.length - 1)
		{
			// There is no next timestamp for the final phrase, so use its estimated spoken duration.
			var finalLineEnd = currentSeconds + finalLineDuration;
			var outStart = Math.max(currentSeconds, finalLineEnd - outDuration);
			if (songSeconds >= outStart)
			{
				var outProgress = Math.max(0, Math.min(1, (songSeconds - outStart) / Math.max(0.01, finalLineEnd - outStart)));
				switch (style.outAnimation)
				{
					case "SLIDE LEFT":
						renderX -= 54 * outProgress;
					case "SLIDE RIGHT":
						renderX += 54 * outProgress;
					case "SLIDE DOWN":
						renderY += 34 * outProgress;
					case "REVEAL":
						shownCount = Std.int(Math.min(shownCount, Math.ceil(activeText.length * (1 - outProgress))));
					default:
				}
				// Always fade the last phrase, including when OUT is set to NONE.
				renderAlpha *= (1 - outProgress);
			}
		}

		shownCount = Std.int(Math.max(0, Math.min(activeText.length, shownCount)));
		if (shownCount < activeText.length)
			shownText = activeText.substr(0, shownCount);

		if (text != shownText) text = shownText;
		x = renderX;
		y = renderY;
		alpha = renderAlpha * Math.max(0, Math.min(1, style.textOpacity));
		visible = shownText.length > 0 && renderAlpha > 0.01;
		updateSubtitleBackground(renderAlpha);
	}

	override public function draw():Void
	{
		if (subtitleBackground != null && subtitleBackground.visible) subtitleBackground.draw();
		super.draw();
	}

	override public function update(elapsed:Float):Void
	{
		var songTime:Float = previewClock ? previewTime : Conductor.songPosition - Conductor.offset;
		if (songTime < lastPosition)
			currentIndex = -1;

		while (currentIndex + 1 < entries.length && songTime >= entries[currentIndex + 1].time)
			currentIndex++;

		renderAt(songTime);
		lastPosition = songTime;
		super.update(elapsed);
	}

	override public function destroy():Void
	{
		entries = null;
		style = null;
		if (subtitleBackground != null)
		{
			subtitleBackground.destroy();
			subtitleBackground = null;
		}
		super.destroy();
	}
}
