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
		var atlasPath:String = null;

		try
		{
			var selection = VsliceOptions.LAST_MOD;
			if (ModsHelper.isModDirEnabled(selection.mod_dir))
				ModsHelper.loadModDir(selection.mod_dir);

			var character = PlayerRegistry.instance.fetchEntry(selection.char_name);
			if (character == null)
				character = PlayerRegistry.instance.fetchEntry(Constants.DEFAULT_CHARACTER);

			if (character != null)
			{
				var djData = character.getFreeplayDJData();
				if (djData != null)
					atlasPath = djData.getAtlasPath();
			}
		}
		catch (e:Dynamic)
		{
			trace('Freeplay DJ preload could not resolve the selected character: $e');
		}

		ModsHelper.loadModDir(previousMod);

		if (atlasPath == null || atlasPath.trim().length == 0)
			return;

		var spriteMapPath:String = EnginePaths.getPath('images/$atlasPath/spritemap1.json');
		var animationPath:String = EnginePaths.getPath('images/$atlasPath/Animation.json');
		var imageKey:String = Language.getFileTranslation('images/$atlasPath/spritemap1') + '.png';
		var texturePath:String = CacheSystem.getTexturePathForPreload(imageKey);

		var loadSpriteJson:Bool = !FlxAtlasSprite.SPRITEMAP_JSONS.exists(spriteMapPath);
		var loadAnimationJson:Bool = !FlxAtlasSprite.ANIMATION_OBJECTS_BY_SOURCE.exists(animationPath);
		var loadBitmap:Bool = !CacheSystem.currentTrackedAssets.exists(imageKey);

		if (!loadSpriteJson && !loadAnimationJson && !loadBitmap)
			return;

		requestedAtlasPath = atlasPath;
		requestedImageKey = imageKey;
		requestedSpriteMapPath = spriteMapPath;
		requestedAnimationPath = animationPath;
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
			EnginePaths.image('$atlasPath/spritemap1');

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
			var cached = null;
			if (bitmap != null)
			{
				try
				{
					cached = CacheSystem.cacheBitmap(requestedImageKey, bitmap);
				}
				catch (e:Dynamic)
				{
					trace('Freeplay DJ bitmap could not be committed to CacheSystem: $e');
				}
			}

			if (cached == null && !CacheSystem.currentTrackedAssets.exists(requestedImageKey))
			{
				try
				{
					EnginePaths.image(requestedAtlasPath + '/spritemap1');
				}
				catch (e:Dynamic)
				{
					trace('Freeplay DJ bitmap fallback failed: $e');
				}
			}
		}

		loading = false;
		ready = true;
		#end
	}
}
