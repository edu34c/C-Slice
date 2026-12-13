package objects;

import backend.Conductor;
import flixel.FlxG;
import backend.Paths;
import flixel.FlxCamera;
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
 * Lightweight gameplay reader for a song's data/<song>/lyrics.json.
 * The time field is an integer millisecond offset from the instrumental's start.
 * It loads once and advances through sorted timestamps without rescanning the array.
 */
class LyricsDisplay extends FlxText
{
	var entries:Array<RuntimeLyricsEntry>;
	var currentIndex:Int = -1;
	var lastPosition:Float = -1;

	public static function create(songName:String, hudCamera:FlxCamera):LyricsDisplay
	{
		if (songName == null || songName.length == 0) return null;

		var formattedSong = Paths.formatToSongPath(songName);
		var lyricsPath = Paths.getPath('data/$formattedSong/lyrics.json');
		if (lyricsPath == null || !NativeFileSystem.exists(lyricsPath)) return null;

		var loaded:Array<RuntimeLyricsEntry> = [];
		try
		{
			var raw = NativeFileSystem.getContent(lyricsPath);
			if (raw == null || StringTools.trim(raw).length == 0) return null;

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
				if (Math.isNaN(timeValue) || timeValue < 0 || lineText.length == 0) continue;
				loaded.push({time: Std.int(timeValue), text: lineText});
			}
		}
		catch (e:Dynamic)
		{
			trace('Lyrics file could not be read for "$songName": ' + Std.string(e));
			return null;
		}

		if (loaded.length == 0) return null;
		loaded.sort(function(a:RuntimeLyricsEntry, b:RuntimeLyricsEntry)
		{
			if (a.time < b.time) return -1;
			if (a.time > b.time) return 1;
			return 0;
		});

		return new LyricsDisplay(loaded, hudCamera);
	}

	private function new(source:Array<RuntimeLyricsEntry>, hudCamera:FlxCamera)
	{
		super(FlxG.width * 0.05, FlxG.height * 0.77, FlxG.width * 0.9, "", 28);
		entries = source;
		setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER);
		// Keep white lyrics readable over bright or animated stage backgrounds.
		borderColor = FlxColor.BLACK;
		borderSize = 2;
		scrollFactor.set();
		if (hudCamera != null) cameras = [hudCamera];
		alignment = CENTER;
		antialiasing = true;
		alpha = 0.96;
		visible = false;
	}

	override public function update(elapsed:Float):Void
	{
		var songTime:Float = Conductor.songPosition - Conductor.offset;
		if (songTime < lastPosition)
			currentIndex = -1;

		while (currentIndex + 1 < entries.length && songTime >= entries[currentIndex + 1].time)
			currentIndex++;

		var nextText = currentIndex >= 0 ? entries[currentIndex].text : "";
		if (text != nextText)
			text = nextText;
		visible = nextText.length > 0;
		lastPosition = songTime;

		super.update(elapsed);
	}

	override public function destroy():Void
	{
		entries = null;
		super.destroy();
	}
}
