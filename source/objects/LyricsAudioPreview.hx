package objects;

import backend.Paths;
import flixel.FlxG;
import flixel.sound.FlxSound;
import flash.media.Sound;
import haxe.Json;
import mikolka.funkin.custom.NativeFileSystem;
import StringTools;

/** Shared synchronized audio preview for both native lyrics editors. */
class LyricsAudioPreview
{
	public var instrumental:FlxSound;
	public var voices:Array<FlxSound> = [];
	public var voiceLabels:Array<String> = [];
	public var isPlaying:Bool = false;
	public var length:Float = 0;
	public var instEnabled:Bool = true;
	public var voiceEnabled:Array<Bool> = [true, true];

	public function new() {}

	public function load(song:String, mod:String):Bool
	{
		stop();
		var instSound = Paths.inst(song);
		if (instSound == null) return false;
		instrumental = makeTrack(instSound);
		length = instrumental.length;
		loadVoiceTracks(song, mod);
		instrumental.onComplete = function() pause();
		return true;
	}

	function makeTrack(source:Sound):FlxSound
	{
		var track = new FlxSound();
		track.autoDestroy = false;
		track.looped = false;
		track.loadEmbedded(source);
		track.volume = 1;
		FlxG.sound.list.add(track);
		return track;
	}

	function readChartCharacters(song:String, mod:String):Array<String>
	{
		var result = ["bf", "dad"];
		var folder = "mods/" + mod + "/data/" + Paths.formatToSongPath(song);
		if (!NativeFileSystem.isDirectory(folder)) return result;
		try
		{
			var files = NativeFileSystem.readDirectory(folder);
			files.sort(function(a:String, b:String):Int
			{
				var aa = a.toLowerCase();
				var bb = b.toLowerCase();
				var aPreferred = aa == Paths.formatToSongPath(song) + ".json";
				var bPreferred = bb == Paths.formatToSongPath(song) + ".json";
				if (aPreferred != bPreferred) return aPreferred ? -1 : 1;
				return aa < bb ? -1 : (aa > bb ? 1 : 0);
			});
			for (file in files)
			{
				if (!file.toLowerCase().endsWith(".json")) continue;
				try
				{
					var raw = NativeFileSystem.getContent(folder + "/" + file);
					var data:Dynamic = Json.parse(raw);
					if (Reflect.hasField(data, "song") && Reflect.field(data, "song") != null)
					{
						var nested = Reflect.field(data, "song");
						if (Reflect.hasField(nested, "player1")) data = nested;
					}
					var p1 = Reflect.field(data, "player1");
					var p2 = Reflect.field(data, "player2");
					if (p1 != null || p2 != null)
					{
						if (p1 != null) result[0] = Std.string(p1);
						if (p2 != null) result[1] = Std.string(p2);
						break;
					}
				}
				catch (fileError:Dynamic) {}
			}
		}
		catch (e:Dynamic) trace("Could not read chart characters for lyric preview: " + Std.string(e));
		return result;
	}

	function vocalsNameForCharacter(character:String, fallback:String):String
	{
		if (character == null || character.length == 0) return fallback;
		try
		{
			var path = Paths.getPath("characters/" + character + ".json", openfl.utils.AssetType.TEXT);
			if (path != null && NativeFileSystem.exists(path))
			{
				var data:Dynamic = Json.parse(NativeFileSystem.getContent(path));
				var value = Reflect.field(data, "vocals_file");
				if (value != null && StringTools.trim(Std.string(value)).length > 0)
					return StringTools.trim(Std.string(value));
			}
		}
		catch (e:Dynamic) trace("Could not read vocals_file for " + character + ": " + Std.string(e));
		return fallback;
	}

	function loadVoiceTracks(song:String, mod:String):Void
	{
		voices = [];
		voiceLabels = [];
		voiceEnabled = [true, true];
		var characters = readChartCharacters(song, mod);
		var playerName = vocalsNameForCharacter(characters[0], "Player");
		var opponentName = vocalsNameForCharacter(characters[1], "Opponent");
		var playerSound = Paths.voices(song, playerName);
		var opponentSound = Paths.voices(song, opponentName);

		if (playerSound != null && playerSound.length > 0)
		{
			voices.push(makeTrack(playerSound));
			voiceLabels.push("VOICES: " + (playerName == "Player" ? characters[0] : playerName));
		}
		else
		{
			var legacy = Paths.voices(song);
			if (legacy != null && legacy.length > 0)
			{
				voices.push(makeTrack(legacy));
				voiceLabels.push("VOICES");
			}
		}

		if (opponentSound != null && opponentSound.length > 0 && opponentSound != playerSound && voices.length < 2)
		{
			voices.push(makeTrack(opponentSound));
			voiceLabels.push("VOICES 2: " + (opponentName == "Opponent" ? characters[1] : opponentName));
		}
	}

	public function play():Void
	{
		if (instrumental == null) return;
		if (instrumental.time >= instrumental.length) seek(0);
		instrumental.volume = instEnabled ? 1 : 0;
		instrumental.play();
		for (i in 0...voices.length)
		{
			voices[i].time = instrumental.time;
			voices[i].volume = voiceEnabled[i] ? 1 : 0;
			voices[i].play();
		}
		isPlaying = true;
	}

	/** Restarts the instrumental and every loaded vocal track together, then resumes playback. */
	public function restart():Void
	{
		if (instrumental == null) return;
		pause();
		seek(0);
		play();
	}

	public function pause():Void
	{
		isPlaying = false;
		if (instrumental != null) instrumental.pause();
		for (voice in voices) voice.pause();
	}

	public function seek(milliseconds:Float):Void
	{
		if (instrumental == null) return;
		var target = Math.max(0, Math.min(instrumental.length, milliseconds));
		instrumental.time = target;
		for (voice in voices) voice.time = Math.min(target, voice.length);
	}

	public function setInstEnabled(enabled:Bool):Void
	{
		instEnabled = enabled;
		if (instrumental != null) instrumental.volume = enabled ? 1 : 0;
	}

	public function setVoiceEnabled(index:Int, enabled:Bool):Void
	{
		if (index < 0 || index >= voices.length) return;
		voiceEnabled[index] = enabled;
		voices[index].volume = enabled ? 1 : 0;
	}

	public function updateSync():Void
	{
		if (!isPlaying || instrumental == null) return;
		for (voice in voices)
			if (voice != null && Math.abs(voice.time - instrumental.time) > 50)
				voice.time = Math.min(instrumental.time, voice.length);
	}

	public function stop():Void
	{
		pause();
		if (instrumental != null)
		{
			FlxG.sound.list.remove(instrumental);
			instrumental.destroy();
			instrumental = null;
		}
		for (voice in voices)
		{
			FlxG.sound.list.remove(voice);
			voice.destroy();
		}
		voices = [];
		voiceLabels = [];
		length = 0;
		isPlaying = false;
	}
}
