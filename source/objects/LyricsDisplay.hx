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
	var order:Int;
}

typedef LyricsDocumentMetadata = {
	var type:String;
	var author:String;
	var authorLabel:String;
	var hasLyrics:Bool;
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
	var frozen:Bool = false;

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

		// Both document types use this exact renderer and JSON structure.
		// If both exist, lyrics has priority; subtitles is the fallback type.
		// The final candidate preserves compatibility with the older folder layout.
		var candidatePaths:Array<String> = getCandidatePaths(formattedSong);

		var loaded:Array<RuntimeLyricsEntry> = null;
		var fallbackStyle = LyricsVisualStyle.getForMod(Mods.currentModDirectory);
		var loadedStyle:LyricsVisualStyle = fallbackStyle.clone();
		for (lyricsPath in candidatePaths)
		{
			if (lyricsPath == null || !NativeFileSystem.exists(lyricsPath)) continue;

			try
			{
				var rawJson = NativeFileSystem.getContent(lyricsPath);
				var expectedType = StringTools.contains(lyricsPath.toLowerCase(), "subtitles-" + formattedSong + ".json") ? "subtitles" : "lyrics";
				var candidate = readEntries(rawJson, formattedSong, expectedType);
				if (candidate != null && candidate.length > 0)
				{
					loaded = candidate;
					loadedStyle = LyricsVisualStyle.fromJson(rawJson, fallbackStyle);
					break;
				}
			}
			catch (e:Dynamic)
			{
				trace('Lyrics file "' + lyricsPath + '" could not be read: ' + Std.string(e));
			}
		}

		if (loaded == null || loaded.length == 0) return null;

		return new LyricsDisplay(loaded, hudCamera, loadedStyle, false);
	}

	/**
	 * Reads author/type metadata from the exact JSON document selected by gameplay.
	 * Candidate priority and validation intentionally match create(), so PauseSubState
	 * cannot display metadata from a different file than the active lyrics.
	 */
	public static function readMetadata(songName:String):LyricsDocumentMetadata
	{
		var unknown:LyricsDocumentMetadata = {type: "Unknown", author: "Unknown", authorLabel: "Lyrics Author", hasLyrics: false};
		if (songName == null || StringTools.trim(songName).length == 0)
			return unknown;

		var formattedSong:String = Paths.formatToSongPath(songName);
		for (lyricsPath in getCandidatePaths(formattedSong))
		{
			if (lyricsPath == null || !NativeFileSystem.exists(lyricsPath)) continue;
			try
			{
				var rawJson:String = NativeFileSystem.getContent(lyricsPath);
				var document:Dynamic = Json.parse(rawJson);
				var documentSong:Dynamic = Reflect.field(document, "song");
				if (!Std.isOfType(documentSong, String)
					|| Paths.formatToSongPath(Std.string(documentSong)) != formattedSong)
					continue;

				var expectedType:String = StringTools.contains(lyricsPath.toLowerCase(), "subtitles-" + formattedSong + ".json")
					? "subtitles" : "lyrics";
				var rawLines:Dynamic = expectedType == "subtitles"
					? Reflect.field(document, "subtitles") : Reflect.field(document, "lyrics");
				if (!Std.isOfType(rawLines, Array)) continue;

				// Pause only needs to know whether this document contains usable entries.
				// Avoid readEntries() here: it reparses the same JSON, allocates every
				// runtime entry and sorts the full lyric list just to display metadata.
				var hasValidEntry:Bool = false;
				for (item in (cast rawLines:Array<Dynamic>))
				{
					if (item == null) continue;
					var rawTime:Dynamic = Reflect.field(item, "time");
					var rawText:Dynamic = Reflect.field(item, "text");
					if (rawTime == null || rawText == null) continue;
					var timeValue:Float = Std.parseFloat(Std.string(rawTime));
					if (!Math.isNaN(timeValue) && timeValue >= 0)
					{
						hasValidEntry = true;
						break;
					}
				}
				if (!hasValidEntry) continue;

				var rawAuthor:Dynamic = Reflect.field(document, "author");
				var rawType:Dynamic = Reflect.field(document, "type");

				var author:String = "Unknown";
				if (Std.isOfType(rawAuthor, String))
				{
					var trimmedAuthor:String = StringTools.trim(cast rawAuthor);
					if (trimmedAuthor.length > 0) author = trimmedAuthor;
				}

				var type:String = "Unknown";
				if (Std.isOfType(rawType, String))
				{
					switch (StringTools.trim(cast rawType).toLowerCase())
					{
						case "lyrics": type = "Lyrics";
						case "subtitles": type = "Subtitles";
						default:
					}
				}

				var authorLabel:String = expectedType == "subtitles" ? "Subtitles Author" : "Lyrics Author";
				return {type: type, author: author, authorLabel: authorLabel, hasLyrics: true};
			}
			catch (e:Dynamic)
			{
				trace('Lyrics metadata file "' + lyricsPath + '" could not be read: ' + Std.string(e));
			}
		}
		return unknown;
	}

	private static function getCandidatePaths(formattedSong:String):Array<String>
	{
		return [
			Paths.getPath('data/$formattedSong/lyrics-$formattedSong.json'),
			Paths.getPath('data/$formattedSong/subtitles-$formattedSong.json')
		];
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
				copy.push({time: entry.time, text: entry.text, order: entry.order});
		if (copy.length == 0) return null;
		return new LyricsDisplay(copy, previewCamera, visualStyle, true);
	}

	public static function readEntries(raw:String, expectedSong:String = null, expectedType:String = null):Array<RuntimeLyricsEntry>
	{
		if (raw == null || StringTools.trim(raw).length == 0) return null;
		var loaded:Array<RuntimeLyricsEntry> = [];
		try
		{
			var parsed:Dynamic = Json.parse(raw);
			// New lyrics documents identify their target chart at the root level.
			// Refuse a missing or mismatched identifier when the caller knows the song.
			if (expectedSong != null)
			{
				var documentSong:Dynamic = Reflect.field(parsed, "song");
				if (!Std.isOfType(documentSong, String)
					|| Paths.formatToSongPath(Std.string(documentSong)) != Paths.formatToSongPath(expectedSong))
				{
					trace('Lyrics JSON song mismatch: expected "' + expectedSong + '", found "' + Std.string(documentSong) + '".');
					return null;
				}
			}

			var documentType:Dynamic = Reflect.field(parsed, "type");
			var resolvedType = expectedType != null ? StringTools.trim(expectedType).toLowerCase()
				: (Std.isOfType(documentType, String) ? StringTools.trim(cast documentType).toLowerCase() : "lyrics");
			var rawLines:Dynamic = resolvedType == "subtitles" ? Reflect.field(parsed, "subtitles") : Reflect.field(parsed, "lyrics");
			if (!Std.isOfType(rawLines, Array)) return null;

			var sourceOrder:Int = 0;
			for (item in (cast rawLines:Array<Dynamic>))
			{
				if (item == null) continue;
				var rawTime:Dynamic = Reflect.field(item, "time");
				var rawText:Dynamic = Reflect.field(item, "text");
				if (rawTime == null || rawText == null) continue;

				var timeValue = Std.parseFloat(Std.string(rawTime));
				var lineText = Std.string(rawText);
				if (Math.isNaN(timeValue) || timeValue < 0) continue;
				// Empty text is reserved for an explicit END marker.
				loaded.push({time: Std.int(timeValue), text: lineText, order: sourceOrder++});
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
			return a.order - b.order;
		});
		return loaded;
	}

	private function new(source:Array<RuntimeLyricsEntry>, hudCamera:FlxCamera, visualStyle:LyricsVisualStyle, usePreviewClock:Bool)
	{
		super(FlxG.width * 0.05, FlxG.height * 0.77, FlxG.width * 0.9, "", 28);
		entries = source;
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
		if (fontPath == null && style.fontFile != null && style.fontFile.length > 0)
		{
			var globalFontFile = LyricsVisualStyle.getGlobal().fontFile;
			if (globalFontFile != null && globalFontFile.length > 0)
				fontPath = mikolka.funkin.custom.NativeFileSystem.getPathLike(globalFontFile);
		}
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

	/** Stops gameplay lyrics on the last rendered frame when the song finishes. */
	public function freeze():Void
	{
		frozen = true;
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
		var lineCount = text.split("\n").length;
		var contentHeight = Math.max(style.fontSize, textField.textHeight);
		if (lineCount > 1)
			contentHeight = Math.max(contentHeight, style.fontSize + (lineCount - 1) * style.fontSize * 1.2);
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
		var lineCount:Int = activeText.split("\n").length;
		var extraTextHeight:Float = Math.max(0, lineCount - 1) * style.fontSize * 1.2;
		switch (style.verticalAlign)
		{
			case "CENTER": renderY -= extraTextHeight * 0.5;
			case "BOTTOM": renderY -= extraTextHeight;
			default:
		}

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
		if (frozen)
		{
			super.update(elapsed);
			return;
		}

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
