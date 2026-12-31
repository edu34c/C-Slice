package mikolka.funkin.sound;

import flixel.FlxG;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.Path;
import lime.app.Future;
import lime.app.Promise;
import lime.media.AudioBuffer;
import lime.net.HTTPRequest;
import lime.net.HTTPRequestHeader;
import openfl.media.Sound;
import openfl.utils.Assets;
#if (target.threaded)
import lime.system.ThreadPool;
#end
#if (target.threaded && !web)
import lime.system.WorkOutput;
#end
#if sys
import sys.io.File;
import sys.FileSystem;
#end



class FlxPartialSound
{
	#if (target.threaded && !web)
	static var pendingLoads:Map<String, Promise<Sound>> = new Map();
	static var pendingLoadJobs:Map<String, Int> = new Map();
	static var pendingLoadTokens:Map<String, Int> = new Map();
	static var partialLoadPool:ThreadPool;
	static var nextLoadToken:Int = 0;
	#end

	static inline function partialCacheKey(path:String, rangeStart:Float, rangeEnd:Float):String
	{
		return path + ".partial-" + rangeStart + "-" + rangeEnd;
	}

	#if (target.threaded && !web)
	static function getPartialLoadPool():ThreadPool
	{
		if (partialLoadPool == null)
		{
			partialLoadPool = new ThreadPool(0, 1);
			partialLoadPool.onComplete.add(completePartialLoad);
			partialLoadPool.onError.add(errorPartialLoad);
		}
		return partialLoadPool;
	}

	static function finishPendingLoad(cacheKey:String, promise:Promise<Sound>, token:Int):Void
	{
		if (pendingLoads.get(cacheKey) == promise && pendingLoadTokens.get(cacheKey) == token)
		{
			pendingLoads.remove(cacheKey);
			pendingLoadJobs.remove(cacheKey);
			pendingLoadTokens.remove(cacheKey);
		}
	}

	static function processPartialLoadJob(state:Dynamic, output:WorkOutput):Void
	{
		try
		{
			switch (state.stage)
			{
				case 0:
					var path:String = state.path;
					if (Path.extension(path) != "ogg")
						throw "Unsupported file type: " + Path.extension(path);

					var data:Bytes = null;
					if (FileSystem.exists(path))
						data = File.getBytes(path);
					else if (Assets.exists(path))
						data = Assets.getBytes(path);

					if (data == null)
						throw "Cannot load file: " + path;

					state.data = data;
					state.size = data.length;
					state.input = new BytesInput(data);
					state.stage = 1;

				case 1:
					var introBytes = Bytes.alloc(16 * 400);
					var input:BytesInput = cast state.input;
					for (i in 0...(16 * 400))
						introBytes.set(i, input.readByte());

					state.intro = cleanOggBytes(introBytes);
					state.stage = 2;

				case 2:
					var size:Int = state.size;
					var rangeMin:Float = state.rangeStart * size;
					var rangeMax:Float = state.rangeEnd * size;
					var segmentLength:Int = Std.int(rangeMax - rangeMin);
					var segmentBytes = Bytes.alloc(segmentLength);
					var input:BytesInput = cast state.input;
					input.position = Std.int(rangeMin);

					var position = 0;
					while (position < segmentLength)
					{
						segmentBytes.set(position, input.readByte());
						position++;
					}

					state.segment = cleanOggBytes(segmentBytes);
					state.stage = 3;

				case 3:
					var intro:Bytes = cast state.intro;
					var segment:Bytes = cast state.segment;
					var combined = Bytes.alloc(intro.length + segment.length);
					combined.blit(0, intro, 0, intro.length);
					combined.blit(intro.length, segment, 0, segment.length);

					@:privateAccess
					{
						intro.b.clear();
						segment.b.clear();
					}

					var input:BytesInput = cast state.input;
					input.close();
					state.data = null;
					state.input = null;
					state.intro = null;
					state.segment = null;
					state.combined = combined;
					state.stage = 4;

				case 4:
					var combined:Bytes = cast state.combined;
					var audioBuffer = parseBytesOgg(combined, true);
					if (audioBuffer == null)
						throw "Failed to decode partial OGG audio";

					state.combined = null;
					output.sendComplete({
						cacheKey: state.cacheKey,
						token: state.token,
						audioBuffer: audioBuffer
					});

				default:
					throw "Invalid partial sound load stage";
			}
		}
		catch (error:Dynamic)
		{
			if (state.input != null)
			{
				try
					(cast state.input : BytesInput).close()
				catch (_:Dynamic) {}
			}
			output.sendError({
				cacheKey: state.cacheKey,
				token: state.token,
				error: error
			});
		}
	}

	static function completePartialLoad(result:Dynamic):Void
	{
		if (result == null)
			return;

		var cacheKey:String = result.cacheKey;
		var token:Null<Int> = pendingLoadTokens.get(cacheKey);
		var promise = pendingLoads.get(cacheKey);
		if (promise == null || token == null || token != result.token || promise.isError)
			return;

		try
		{
			var audioBuffer:AudioBuffer = cast result.audioBuffer;
			if (audioBuffer == null)
				throw "Failed to create partial audio buffer";

			var sound = Sound.fromAudioBuffer(audioBuffer);
			Assets.cache.setSound(cacheKey, sound);
			finishPendingLoad(cacheKey, promise, result.token);
			promise.complete(sound);
		}
		catch (error:Dynamic)
		{
			finishPendingLoad(cacheKey, promise, result.token);
			promise.error(error);
		}
	}

	static function errorPartialLoad(result:Dynamic):Void
	{
		if (result == null)
			return;

		var cacheKey:String = result.cacheKey;
		var token:Null<Int> = pendingLoadTokens.get(cacheKey);
		var promise = pendingLoads.get(cacheKey);
		if (promise == null || token == null || token != result.token || promise.isError)
			return;

		finishPendingLoad(cacheKey, promise, result.token);
		promise.error(result.error);
	}
	#end

	public static function cancelPartialLoad(path:String, ?rangeStart:Float = 0, ?rangeEnd:Float = 1):Void
	{
		#if (target.threaded && !web)
		var cacheKey = partialCacheKey(path, rangeStart, rangeEnd);
		var promise = pendingLoads.get(cacheKey);
		if (promise == null)
			return;

		var jobId = pendingLoadJobs.get(cacheKey);
		if (jobId != null && partialLoadPool != null)
			partialLoadPool.cancelJob(jobId);

		pendingLoads.remove(cacheKey);
		pendingLoadJobs.remove(cacheKey);
		pendingLoadTokens.remove(cacheKey);
		promise.error("Cancelled partial sound load");
		#end
	}
	/**
	 * Loads partial sound bytes from a file, returning a Sound object.
	 * Will play the sound after loading via FlxG.sound.play()
	 * @param path
	 * @param rangeStart what percent of the song should it start at
	 * @param rangeEnd what percent of the song should it end at
	 * @return Future<Sound>
	 */
	public static function partialLoadAndPlayFile(path:String, ?rangeStart:Float = 0, ?rangeEnd:Float = 1):Future<Sound>
	{
		return partialLoadFromFile(path, rangeStart, rangeEnd).future.onComplete(function(sound:Sound)
		{
			FlxG.sound.play(sound);
		});
	}

	/**
	 * Loads partial sound bytes from a file, returning a Sound object.
	 * Will load via HTTP Range header on HTML5, and load the bytes from the file on native.
	 * On subsequent calls, will return a cached Sound object from Assets.cache
	 * @param path
	 * @param rangeStart what percent of the song should it start at
	 * @param rangeEnd what percent of the song should it end at
	 * @return Future<Sound>
	 */
	public static function partialLoadFromFile(path:String, ?rangeStart:Float = 0, ?rangeEnd:Float = 1, ?paddedIntro:Bool = false):Promise<Sound>
	{
		var promise:Promise<Sound> = new Promise<Sound>();
		var cacheKey = partialCacheKey(path, rangeStart, rangeEnd);

		if (Assets.cache.hasSound(cacheKey))
		{
			promise.complete(Assets.cache.getSound(cacheKey));
			return promise;
		}

		#if (target.threaded && !web)
		var existingLoad = pendingLoads.get(cacheKey);
		if (existingLoad != null)
			return existingLoad;
		#end

		#if web
		requestContentLength(path).onComplete(function(contentLength:Int)
		{
			var startByte:Int = Std.int(contentLength * rangeStart);
			var endByte:Int = Std.int(contentLength * rangeEnd);
			var byteRange:String = startByte + '-' + endByte;

			// for ogg files, we want to get a certain amount of header info stored at the beginning of the file
			// which I believe helps initiate the audio stream properly for any section of audio
			// 0-6400 is a random guess, could be fuckie with other audio
			if (Path.extension(path) == "ogg")
				byteRange = '0-' + Std.string(16 * 400);

			var http = new HTTPRequest<Bytes>(path);
			var rangeHeader:HTTPRequestHeader = new HTTPRequestHeader("Range", "bytes=" + byteRange);
			http.headers.push(rangeHeader);

			http.load().onComplete(function(data:Bytes)
			{
				var audioBuffer:AudioBuffer = new AudioBuffer();
				switch (Path.extension(path))
				{

					case "ogg":
						var httpFull = new HTTPRequest<Bytes>(path);

						rangeHeader = new HTTPRequestHeader("Range", "bytes=" + startByte + '-' + endByte);
						httpFull.headers.push(rangeHeader);
						httpFull.load().onComplete(function(fullOggData)
						{
							var cleanIntroBytes = cleanOggBytes(data);
							var cleanFullBytes = cleanOggBytes(fullOggData);
							var fullBytes = Bytes.alloc(cleanIntroBytes.length + cleanFullBytes.length);
							fullBytes.blit(0, cleanIntroBytes, 0, cleanIntroBytes.length);
							fullBytes.blit(cleanIntroBytes.length, cleanFullBytes, 0, cleanFullBytes.length);

							audioBuffer = parseBytesOgg(fullBytes, true);
							Assets.cache.setSound(path + ".partial-" + rangeStart + "-" + rangeEnd, Sound.fromAudioBuffer(audioBuffer));
							promise.complete(Sound.fromAudioBuffer(audioBuffer));
						});

					default:
						promise.error("Unsupported file type: " + Path.extension(path));
				}
			});
		});

		return promise;
		#else
		if (!FileSystem.exists(path) && !Assets.exists(path))
		{
			FlxG.log.warn("Could not find audio file for partial playback: " + path);
			return null;
		}

		#if (target.threaded && !web)
		pendingLoads.set(cacheKey, promise);
		var token = nextLoadToken++;
		pendingLoadTokens.set(cacheKey, token);

		try
		{
			var state:Dynamic = {
				cacheKey: cacheKey,
				path: path,
				rangeStart: rangeStart,
				rangeEnd: rangeEnd,
				token: token,
				stage: 0
			};
			var jobId = getPartialLoadPool().run(processPartialLoadJob, state);
			pendingLoadJobs.set(cacheKey, jobId);
		}
		catch (error:Dynamic)
		{
			pendingLoads.remove(cacheKey);
			pendingLoadJobs.remove(cacheKey);
			pendingLoadTokens.remove(cacheKey);
			promise.error(error);
		}
		#else
		promise.error("Background partial sound loading is unavailable on this target");
		#end

		return promise;
		#end
	}

	static function requestContentLength(path:String):Future<Int>
	{
		var promise:Promise<Int> = new Promise<Int>();
		var fileLengthInBytes:Int = 0;
		var httpFileLength = new HTTPRequest<Bytes>(path);
		httpFileLength.headers.push(new HTTPRequestHeader("Accept-Ranges", "bytes"));
		httpFileLength.method = HEAD;
		httpFileLength.enableResponseHeaders = true;

		httpFileLength.load(path).onComplete(function(data:Bytes)
		{
			var contentLengthHeader:HTTPRequestHeader = httpFileLength.responseHeaders.filter(function(header:HTTPRequestHeader)
			{
				return header.name == "content-length";
			})[0];

			promise.complete(Std.parseInt(contentLengthHeader.value));
		});

		return promise.future;
	}

	public static function parseBytesOgg(data:Bytes, skipCleaning:Bool = false):AudioBuffer
	{
		var cleanedBytes = skipCleaning ? data : cleanOggBytes(data);
		return AudioBuffer.fromBytes(cleanedBytes);
	}

	static function cleanOggBytes(data:Bytes):Bytes
	{
		var byteInput:BytesInput = new BytesInput(data);
		var firstByte:Int = -1;
		var lastByte:Int = -1;
		var oggString:String = "";

		for (byte in 0...data.length)
		{
			var byteValue = byteInput.readByte();

			if (byteValue == "O".code || byteValue == "g".code || byteValue == "S".code)
				oggString += String.fromCharCode(byteValue);
			else
				oggString = "";

			if (oggString == "OggS")
			{
				if (firstByte == -1)
				{
					firstByte = byte - 3;
					data.set(byte + 2, 2);
				}

				lastByte = byte - 3;

				var version = data.get(byte + 1);
				var headerType = data.get(byte + 2);
			}
		}

		var byteLength = lastByte - firstByte;

		var output = Bytes.alloc(byteLength + 1);
		output.blit(0, data, firstByte, byteLength);

		@:privateAccess
		#if js
		data.b.slice(0,0);
		#else
		data.b.clear();
		#end
		return output;
	}

	#if (target.threaded)
	public static function loadBytes(path:String, ?onThreadPool:ThreadPool->Void):Future<Bytes>
	{
		var promise = new Promise<Bytes>();
		var threadPool = new ThreadPool();
		if (onThreadPool != null)
			onThreadPool(threadPool);
		var bytes:Null<Bytes> = null;

		function doWork(state:Dynamic)
		{
			if ((!FileSystem.exists(path) && !Assets.exists(path)) || path == null)
				threadPool.sendError({path: path, promise: promise, error: "ERROR: Failed to load bytes for Asset " + path + " Because it dosen't exist."});
			else
			{
				if (FileSystem.exists(path))
				{
					bytes = File.getBytes(path);
				}
				else
				{
					bytes = Assets.getBytes(path);
				}

				if (bytes != null)
				{
					threadPool.sendProgress({
						path: path,
						promise: promise,
						bytesLoaded: bytes.length,
						bytesTotal: bytes.length
					});

					threadPool.sendComplete({path: path, promise: promise, result: bytes});
				}
				else
				{
					threadPool.sendError({path: path, promise: promise, error: "Cannot load file: " + path});
				}
			}
		}

		function onProgress(state:Dynamic)
		{
			if (promise.isComplete || promise.isError)
				return;
			promise.progress(state.bytesLoaded, state.bytesTotal);
		}

		function onComplete(state:Dynamic)
		{
			if (promise.isError)
				return;
			promise.complete(bytes);
		}

		threadPool.doWork.add(doWork);
		threadPool.onProgress.add(onProgress);
		threadPool.onComplete.add(onComplete);
		threadPool.onError.add((state:Dynamic) -> promise.error({error: state.error, responseData: null}));

		threadPool.queue({});

		return promise.future;
	}
	#end
}