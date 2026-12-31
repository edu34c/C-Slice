package mikolka.vslice.freeplay;

import backend.CacheSystem;
import backend.Paths as EnginePaths;
import haxe.Json;
import mikolka.compatibility.ModsHelper;
import mikolka.compatibility.VsliceOptions;
import mikolka.funkin.FlxAtlasSprite;
import mikolka.funkin.custom.NativeFileSystem;
import mikolka.funkin.players.PlayerRegistry;
import openfl.display.BitmapData;
#if cpp
import sys.thread.Mutex;
import sys.thread.Thread;
#end

using StringTools;

class FreeplayDJPreloader
{
	static var ready:Bool = true;
	static var loading:Bool = false;
	static var requestedAtlasPath:String = null;
	static var requestedImageKey:String = null;
	static var requestedSpriteMapPath:String = null;
	static var requestedAnimationPath:String = null;
	static var requestedModDirectory:String = "";
	static var needsBitmap:Bool = false;
	static var needsAstcFallback:Bool = false;

	#if cpp
	static final mutex:Mutex = new Mutex();
	static var resultReady:Bool = false;
	static var resultBitmap:BitmapData = null;
	static var resultSpriteJson:String = null;
	static var resultAnimationObject:Dynamic = null;
	static var resultError:String = null;
	#end

	public static function isReady():Bool
	{
		return ready && !loading;
	}

	public static function prepareCurrent():Void
	{
		if (loading)
			return;

		ready = true;
		if (VsliceOptions.LOW_QUALITY)
			return;

		var previousMod:String = ModsHelper.getActiveMod();
		var selection = VsliceOptions.LAST_MOD;
		var selectedMod:String = selection.mod_dir;
		var atlasPath:String = null;
		var spriteMapPath:String = null;
		var animationPath:String = null;
		var imageKey:String = null;
		var texturePath:String = null;

		try
		{
			if (ModsHelper.isModDirEnabled(selectedMod))
				ModsHelper.loadModDir(selectedMod);

			var character = PlayerRegistry.instance.fetchEntry(selection.char_name);
			if (character == null)
				character = PlayerRegistry.instance.fetchEntry(Constants.DEFAULT_CHARACTER);

			if (character != null)
			{
				var djData = character.getFreeplayDJData();
				if (djData != null)
					atlasPath = djData.getAtlasPath();
			}

			if (atlasPath != null && atlasPath.trim().length > 0)
			{
				// FreeplayDJ loads its atlas while this character's saved mod is active.
				ModsHelper.loadModDir(selectedMod);
				spriteMapPath = EnginePaths.getPath('images/$atlasPath/spritemap1.json');
				animationPath = EnginePaths.getPath('images/$atlasPath/Animation.json');
				imageKey = Language.getFileTranslation('images/$atlasPath/spritemap1') + '.png';
				texturePath = CacheSystem.getTexturePathForPreload(imageKey);
			}
		}
		catch (e:Dynamic)
		{
			trace('Freeplay DJ preload could not resolve the selected character: $e');
		}

		ModsHelper.loadModDir(previousMod);

		if (atlasPath == null || atlasPath.trim().length == 0 || spriteMapPath == null || animationPath == null || imageKey == null)
			return;

		var loadSpriteJson:Bool = !FlxAtlasSprite.SPRITEMAP_JSONS.exists(spriteMapPath);
		var loadAnimationJson:Bool = !FlxAtlasSprite.ANIMATION_OBJECTS_BY_SOURCE.exists(animationPath);
		var loadBitmap:Bool = !CacheSystem.currentTrackedAssets.exists(imageKey);

		if (!loadSpriteJson && !loadAnimationJson && !loadBitmap)
			return;

		requestedAtlasPath = atlasPath;
		requestedImageKey = imageKey;
		requestedSpriteMapPath = spriteMapPath;
		requestedAnimationPath = animationPath;
		requestedModDirectory = selectedMod;
		needsBitmap = loadBitmap;
		needsAstcFallback = loadBitmap && texturePath != null && texturePath.toLowerCase().endsWith('.astc');

		ready = false;
		loading = true;

		#if cpp
		mutex.acquire();
		resultReady = false;
		resultBitmap = null;
		resultSpriteJson = null;
		resultAnimationObject = null;
		resultError = null;
		mutex.release();

		try
		{
			Thread.create(function()
			{
				var spriteJson:String = null;
				var animationObject:Dynamic = null;
				var bitmap:BitmapData = null;
				var errors:Array<String> = [];

				if (loadSpriteJson)
				{
					try
					{
						spriteJson = NativeFileSystem.getContent(spriteMapPath);
					}
					catch (e:Dynamic)
					{
						errors.push('sprite map: ' + Std.string(e));
					}
				}

				if (loadAnimationJson)
				{
					try
					{
						var animationText:String = NativeFileSystem.getContent(animationPath);
						if (animationText != null)
						{
							if (animationText.length > 0 && animationText.charCodeAt(0) == 0xFEFF)
								animationText = animationText.substr(1);
							animationObject = Json.parse(animationText);
						}
					}
					catch (e:Dynamic)
					{
						errors.push('animation JSON: ' + Std.string(e));
					}
				}

				if (loadBitmap && !needsAstcFallback)
				{
					try
					{
						bitmap = NativeFileSystem.getBitmap(texturePath);
					}
					catch (e:Dynamic)
					{
						errors.push('atlas bitmap: ' + Std.string(e));
					}
				}

				mutex.acquire();
				resultSpriteJson = spriteJson;
				resultAnimationObject = animationObject;
				resultBitmap = bitmap;
				resultError = errors.length > 0 ? errors.join('; ') : null;
				resultReady = true;
				mutex.release();
			});
		}
		catch (e:Dynamic)
		{
			loading = false;
			ready = true;
			trace('Freeplay DJ background preload could not start: $e');
		}
		#else
		var spriteJson:String = null;
		var animationObject:Dynamic = null;

		if (loadSpriteJson)
			spriteJson = NativeFileSystem.getContent(spriteMapPath);
		if (loadAnimationJson)
		{
			var animationText:String = NativeFileSystem.getContent(animationPath);
			if (animationText != null)
			{
				if (animationText.length > 0 && animationText.charCodeAt(0) == 0xFEFF)
					animationText = animationText.substr(1);
				try
				{
					animationObject = Json.parse(animationText);
				}
				catch (e:Dynamic)
				{
					trace('Freeplay DJ animation JSON could not be parsed: $e');
				}
			}
		}

		if (spriteJson != null)
			FlxAtlasSprite.SPRITEMAP_JSONS.set(spriteMapPath, spriteJson);
		if (animationObject != null)
			FlxAtlasSprite.ANIMATION_OBJECTS_BY_SOURCE.set(animationPath, animationObject);
		if (loadBitmap)
		{
			var previousMod:String = ModsHelper.getActiveMod();
			try
			{
				ModsHelper.loadModDir(selectedMod);
				EnginePaths.image('$atlasPath/spritemap1');
			}
			catch (e:Dynamic)
			{
				trace('Freeplay DJ bitmap preload fallback failed: $e');
			}
			ModsHelper.loadModDir(previousMod);
		}

		loading = false;
		ready = true;
		#end
	}

	public static function update():Void
	{
		#if cpp
		if (!loading)
			return;

		var hasResult:Bool = false;
		var bitmap:BitmapData = null;
		var spriteJson:String = null;
		var animationObject:Dynamic = null;
		var error:String = null;

		mutex.acquire();
		if (resultReady)
		{
			hasResult = true;
			bitmap = resultBitmap;
			spriteJson = resultSpriteJson;
			animationObject = resultAnimationObject;
			error = resultError;
			resultBitmap = null;
			resultSpriteJson = null;
			resultAnimationObject = null;
			resultError = null;
			resultReady = false;
		}
		mutex.release();

		if (!hasResult)
			return;

		if (spriteJson != null)
			FlxAtlasSprite.SPRITEMAP_JSONS.set(requestedSpriteMapPath, spriteJson);
		if (animationObject != null)
			FlxAtlasSprite.ANIMATION_OBJECTS_BY_SOURCE.set(requestedAnimationPath, animationObject);

		if (error != null)
			trace('Freeplay DJ preload warning: $error');

		if (needsBitmap && !CacheSystem.currentTrackedAssets.exists(requestedImageKey))
		{
			var cacheSucceeded:Bool = false;
			if (bitmap != null)
			{
				try
				{
					cacheSucceeded = CacheSystem.cacheBitmap(requestedImageKey, bitmap) != null;
				}
				catch (e:Dynamic)
				{
					trace('Freeplay DJ bitmap could not be committed to CacheSystem: $e');
				}
			}

			if (!cacheSucceeded && !CacheSystem.currentTrackedAssets.exists(requestedImageKey))
			{
				var previousMod:String = ModsHelper.getActiveMod();
				try
				{
					ModsHelper.loadModDir(requestedModDirectory);
					EnginePaths.image(requestedAtlasPath + '/spritemap1');
				}
				catch (e:Dynamic)
				{
					trace('Freeplay DJ bitmap fallback failed: $e');
				}
				ModsHelper.loadModDir(previousMod);
			}
		}

		loading = false;
		ready = true;
		#end
	}
}
