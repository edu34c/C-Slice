package substates;

import mikolka.funkin.custom.mobile.MobileScaleMode;
import mikolka.funkin.custom.NativeFileSystem;
import mikolka.vslice.freeplay.FreeplayState;
import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.util.FlxStringUtil;
import flixel.addons.transition.FlxTransitionableState;
import mikolka.vslice.StickerSubState;
import flixel.input.touch.FlxTouch;
import flixel.text.FlxText.FlxTextAlign;
#if TOUCH_CONTROLS_ALLOWED
import mobile.objects.TouchPad;
#end

class PauseSubState extends MusicBeatSubstate
{
	var grpMenuShit:FlxTypedGroup<Alphabet>;

	var menuItems:Array<String> = [];
	var chartingMenuItems:Array<String> = [];
	var inChartingMenu:Bool = false;
	var menuItemsOG:Array<String> = [
		'Resume',
		'Restart Song',
		#if TOUCH_CONTROLS_ALLOWED 'Chart Editor', #end
		'Change Difficulty',
		'Exit to menu'
	];
	var difficultyChoices:Array<String> = [];
	var difficultyChoiceIndices:Array<Int> = [];
	var curSelected:Int = 0;
	var curSelectedPartial:Float = 0;
	var pauseMenuSpacing:Float = 105;
	var touchPressedIndex:Int = -1;
	var touchPressedID:Int = -1;
	var touchPressedSettings:Bool = false;
	var pauseOptionsIcon:FlxSprite;

	var pauseMusic:FlxSound;
	var practiceText:FlxText;
	var botplayText:FlxText;
	var pauseMetadataSongY:Float = 0;
	var pauseMetadataLineSpacing:Float = 32;
	var skipTimeText:FlxText;
	var skipTimeTracker:Alphabet;
	var curTime:Float = Math.max(0, Conductor.songPosition);

	var missingTextBG:FlxSprite;
	var missingText:FlxText;
	var pauseBackground:FlxSprite;
	var isClosing:Bool = false;

	var inVid:Bool;

	public var cutscene_allowSkipping = true;
	public var cutscene_hardReset = true;
	public var cutscene_type = true;
	public var specialAction:PauseSpecialAction = PauseSpecialAction.NOTHING;

	var cutscene_branding:String = 'lol';
	var cutscene_resetTxt:String = 'lol';
	var cutscene_skipTxt:String = 'lol';

	public static var songName:String = null;

	public function new(inCutscene:Bool = false, type:PauseType = PauseType.CUTSCENE)
	{
		super();
		cutscene_branding = switch (type)
		{
			case VIDEO: Language.getPhrase("pause_branding_video", "Video");
			case CUTSCENE: Language.getPhrase("pause_branding_cutscene", "Cutscene");
			case DIALOGUE: Language.getPhrase("pause_branding_dialogue", "Dialogue");
		};
		cutscene_resetTxt = Language.getPhrase("pause_branding_restart", 'Restart {1}', [cutscene_branding]);
		cutscene_skipTxt = Language.getPhrase("pause_branding_skip", 'Skip {1}', [cutscene_branding]);
		this.inVid = inCutscene;
	}

	override function create()
	{
		controls.isInSubstate = true;
		if (PlayState.chartingMode)
		{
			menuItemsOG.insert(3, 'Charting Options');
			chartingMenuItems.push('Leave Charting Mode');
			if (!PlayState.instance.startingSong)
				chartingMenuItems.push('Skip Time');
			chartingMenuItems.push('End Song');
			chartingMenuItems.push('Toggle Practice Mode');
			chartingMenuItems.push('Toggle Botplay');
			chartingMenuItems.push('BACK');
		}
		else if (PlayState.instance.practiceMode && !PlayState.instance.startingSong)
			menuItemsOG.insert(3, 'Skip Time');
		if (inVid)
		{
			menuItems = ['Resume', cutscene_resetTxt, cutscene_skipTxt, 'Exit to menu'];
			if (!cutscene_allowSkipping)
				menuItems.remove(cutscene_skipTxt);
		}
		else
			menuItems = menuItemsOG;

		if (!inVid && PlayState.SONG != null)
		{
			var songLowercase:String = Paths.formatToSongPath(PlayState.SONG.song);
			var useErect:Bool = FreeplayMeta.getMeta(songLowercase).allowErectVariants;

			for (i in 0...Difficulty.list.length)
			{
				var diff:String = Difficulty.getString(i);
				var diffName:String = Difficulty.getString(i, false);

				// Story Mode follows V-Slice: only expose the standard campaign difficulties.
				// Freeplay keeps the complete difficulty list, including Erect variants.
				if (PlayState.isStoryMode && !Difficulty.defaultList.contains(diffName))
					continue;

				var chartSongName:String = songLowercase;

				if (useErect)
				{
					if (chartSongName.endsWith("-erect") && diffName != "Erect" && diffName != "Nightmare")
						chartSongName = chartSongName.substring(0, chartSongName.length - "-erect".length);
					else if (!chartSongName.endsWith("-erect") && (diffName == "Erect" || diffName == "Nightmare"))
						chartSongName += "-erect";
				}

				var chartName:String = Highscore.formatSong(chartSongName, i);
				if (NativeFileSystem.exists(Paths.json('$chartSongName/$chartName')))
				{
					difficultyChoices.push(diff);
					difficultyChoiceIndices.push(i);
				}
			}
		}
		difficultyChoices.push('BACK');

		pauseMusic = new FlxSound();
		try
		{
			var pauseSong:String = getPauseSong();
			if (pauseSong != null)
				pauseMusic.loadEmbedded(Paths.music(pauseSong), true, true);
		}
		catch (e:Dynamic)
		{
			trace("No pause music!");
		}
		pauseMusic.volume = 0;
		pauseMusic.play(false, FlxG.random.int(0, Std.int(pauseMusic.length / 2)));

		FlxG.sound.list.add(pauseMusic);

		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		pauseBackground = bg;
		bg.scale.set(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);

		var metadataRightInset:Float = Math.max(40, MobileScaleMode.gameNotchSize.x);
		var metadataTextX:Float = 20;
		var metadataWidth:Float = FlxG.camera.width - metadataRightInset;
		var levelInfo:FlxText = new FlxText(metadataTextX, FlxG.height - 140, metadataWidth, PlayState.SONG.song, 32);
		levelInfo.scrollFactor.set();
		levelInfo.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		levelInfo.updateHitbox();
		add(levelInfo);

		var rawArtist:Dynamic = PlayState.SONG != null ? Reflect.field(PlayState.SONG, 'artist') : null;
		var rawCharter:Dynamic = PlayState.SONG != null ? Reflect.field(PlayState.SONG, 'charter') : null;
		var artist:String = Std.isOfType(rawArtist, String) ? cast rawArtist : '';
		var charter:String = Std.isOfType(rawCharter, String) ? cast rawCharter : '';
		var hasArtist:Bool = !~/^\s*$/.match(artist);
		var hasCharter:Bool = !~/^\s*$/.match(charter);
		var lyricsMetadata = objects.LyricsDisplay.readMetadata(PlayState.SONG != null ? PlayState.SONG.song : null);
		var hasLyricsMetadata:Bool = lyricsMetadata != null && lyricsMetadata.hasLyrics;
		var lyricsAuthor:String = lyricsMetadata != null && lyricsMetadata.author != null ? lyricsMetadata.author : "Unknown";
		var lyricsAuthorLabel:String = lyricsMetadata != null && lyricsMetadata.authorLabel != null
			? lyricsMetadata.authorLabel : "Lyrics Author";
		var lyricsType:String = lyricsMetadata != null && lyricsMetadata.type != null ? lyricsMetadata.type : "Unknown";
		var metadataLineSpacing:Float = 32;
		var metadataBottom:Float = 24;
		var metadataRowCount:Int = hasLyricsMetadata ? 5 : 4;
		var metadataSongY:Float = FlxG.height - metadataBottom - metadataLineSpacing * metadataRowCount;
		// Keep metadata anchored to the same bottom edge; omit the lyrics row entirely when no valid lyrics exist.
		levelInfo.y = metadataSongY;
		var difficultyY:Float = metadataSongY + metadataLineSpacing * (hasLyricsMetadata ? 3 : 2);
		var ballsY:Float = metadataSongY + metadataLineSpacing * (hasLyricsMetadata ? 4 : 3);
		var metadataText:FlxText = new FlxText(metadataTextX, metadataSongY + metadataLineSpacing, metadataWidth, 'Artist: ' + (hasArtist ? artist : 'Unknown'), 32);
		metadataText.scrollFactor.set();
		metadataText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		metadataText.updateHitbox();
		metadataText.alpha = 0;
		metadataText.x = 20;
		add(metadataText);
		FlxTween.tween(metadataText, {alpha: 1, y: metadataText.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.45});
		startMetadataRotation(metadataText, hasArtist ? artist : 'Unknown', hasCharter ? charter : 'Unknown', true);

		var lyricsMetadataText:FlxText = null;
		if (hasLyricsMetadata)
		{
			lyricsMetadataText = new FlxText(metadataTextX, metadataSongY + metadataLineSpacing * 2,
				metadataWidth, lyricsAuthorLabel + ': ' + lyricsAuthor, 32);
			lyricsMetadataText.scrollFactor.set();
			lyricsMetadataText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
			lyricsMetadataText.updateHitbox();
			lyricsMetadataText.alpha = 0;
			lyricsMetadataText.x = 20;
			add(lyricsMetadataText);
			FlxTween.tween(lyricsMetadataText, {alpha: 1, y: lyricsMetadataText.y + 5}, 0.4,
				{ease: FlxEase.quartInOut, startDelay: 0.45});
			startLyricsMetadataRotation(lyricsMetadataText, lyricsAuthor, lyricsAuthorLabel, lyricsType, true);
		}

		var levelDifficulty:FlxText = new FlxText(metadataTextX, difficultyY, metadataWidth,
			Language.getPhrase("pause_difficulty", "Difficulty: {1}", [CoolUtil.FUL(Difficulty.getString())]), 32);
		levelDifficulty.scrollFactor.set();
		levelDifficulty.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		levelDifficulty.updateHitbox();
		add(levelDifficulty);

		var ballsTxt = inVid ? Language.getPhrase("pause_branding", '{1} Paused',
			[cutscene_branding]) : Language.getPhrase("blueballed", "{1} Blue Balls", [PlayState.deathCounter]);
		var blueballedTxt:FlxText = new FlxText(metadataTextX, ballsY, metadataWidth, ballsTxt, 32);
		blueballedTxt.scrollFactor.set();
		blueballedTxt.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		blueballedTxt.updateHitbox();
		add(blueballedTxt);

		pauseMetadataSongY = metadataSongY;
		pauseMetadataLineSpacing = metadataLineSpacing;

		practiceText = new FlxText(metadataTextX, metadataSongY - metadataLineSpacing, metadataWidth, Language.getPhrase("Practice Mode").toUpperCase(), 32);
		practiceText.scrollFactor.set();
		practiceText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		practiceText.updateHitbox();
		practiceText.visible = PlayState.instance.practiceMode;
		add(practiceText);

		botplayText = new FlxText(20, metadataSongY - metadataLineSpacing, metadataWidth, Language.getPhrase("Botplay").toUpperCase(), 32);
		botplayText.scrollFactor.set();
		botplayText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.RIGHT);
		botplayText.updateHitbox();
		botplayText.visible = PlayState.instance.cpuControlled;
		add(botplayText);
		updatePauseModeIndicators();

		var chartingText:FlxText = new FlxText(20, 20, FlxG.camera.width - 40, Language.getPhrase("Charting Mode").toUpperCase(), 32);
		chartingText.scrollFactor.set();
		chartingText.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, FlxTextAlign.CENTER);
		chartingText.updateHitbox();
		chartingText.visible = PlayState.chartingMode;
		add(chartingText);

		if (!inVid)
		{
			pauseOptionsIcon = new FlxSprite().loadGraphic(Paths.image('IconOptionsPause'));
			pauseOptionsIcon.setGraphicSize(Std.int(pauseOptionsIcon.width * 0.30));
			pauseOptionsIcon.updateHitbox();
			pauseOptionsIcon.x = FlxG.camera.width - Math.max(24, MobileScaleMode.gameNotchSize.x) - pauseOptionsIcon.width;
			pauseOptionsIcon.y = -pauseOptionsIcon.height - 12;
			pauseOptionsIcon.alpha = 0;
			pauseOptionsIcon.scrollFactor.set();
			pauseOptionsIcon.antialiasing = ClientPrefs.data.antialiasing;
			add(pauseOptionsIcon);
			FlxTween.tween(pauseOptionsIcon, {y: 20, alpha: 1}, 0.7, {ease: FlxEase.backOut});
		}

		blueballedTxt.alpha = 0;
		levelDifficulty.alpha = 0;
		levelInfo.alpha = 0;

		levelInfo.x = metadataText.x = levelDifficulty.x = blueballedTxt.x = practiceText.x = botplayText.x = chartingText.x = metadataTextX;
		if (lyricsMetadataText != null) lyricsMetadataText.x = metadataTextX;

		FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartInOut});
		FlxTween.tween(levelInfo, {alpha: 1, y: levelInfo.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.3});
		FlxTween.tween(levelDifficulty, {alpha: 1, y: levelDifficulty.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.6});
		FlxTween.tween(blueballedTxt, {alpha: 1, y: blueballedTxt.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.75});

		grpMenuShit = new FlxTypedGroup<Alphabet>();
		add(grpMenuShit);

		missingTextBG = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		missingTextBG.scale.set(FlxG.width, FlxG.height);
		missingTextBG.updateHitbox();
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		regenMenu();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad('LEFT_RIGHT', 'NONE');
		addTouchPadCamera();
		touchPad.visible = false;
		touchPad.alpha = FlxMath.bound(ClientPrefs.data.controlsAlpha, 0.65, 1);
		touchPad.buttonLeft.setPosition(FlxG.width * 0.5 - touchPad.buttonLeft.width - 12, FlxG.height - touchPad.buttonLeft.height - 24);
		touchPad.buttonRight.setPosition(FlxG.width * 0.5 + 12, FlxG.height - touchPad.buttonRight.height - 24);
		#end

		super.create();
	}

	function updatePauseModeIndicators():Void
	{
		if (practiceText == null || botplayText == null || PlayState.instance == null)
			return;

		var practiceActive:Bool = PlayState.instance.practiceMode;
		var botplayActive:Bool = PlayState.instance.cpuControlled;
		practiceText.visible = practiceActive;
		botplayText.visible = botplayActive;

		var firstIndicatorY:Float = pauseMetadataSongY - pauseMetadataLineSpacing;
		if (practiceActive && botplayActive)
		{
			botplayText.y = firstIndicatorY - pauseMetadataLineSpacing;
			practiceText.y = firstIndicatorY;
		}
		else if (botplayActive)
		{
			botplayText.y = firstIndicatorY;
			practiceText.y = firstIndicatorY;
		}
		else
		{
			practiceText.y = firstIndicatorY;
			botplayText.y = firstIndicatorY;
		}

		practiceText.x = botplayText.x = 20;
	}

	function isTouchOverMenuItem(touch:FlxTouch, item:Alphabet):Bool
	{
		if (item == null || !item.exists || !item.visible || item.alpha <= 0.05)
			return false;

		// Alphabet is a FlxSpriteGroup. Flixel's pointer overlap handles its
		// members and camera transforms, so test the complete menu entry.
		var menuCamera:FlxCamera = (cameras != null && cameras.length > 0) ? cameras[0] : FlxG.camera;
		return touch.overlaps(item, menuCamera);
	}

	function handlePauseTouch():Void
	{
		#if TOUCH_CONTROLS_ALLOWED
		var menuCamera:FlxCamera = (cameras != null && cameras.length > 0) ? cameras[0] : FlxG.camera;
		for (touch in FlxG.touches.list)
		{
			if (touch.justPressed && touchPressedID == -1)
			{
				touchPressedID = touch.touchPointID;
				touchPressedIndex = -1;
				touchPressedSettings = pauseOptionsIcon != null && pauseOptionsIcon.visible && touch.overlaps(pauseOptionsIcon, menuCamera);
				if (!touchPressedSettings)
				{
					for (i in 0...grpMenuShit.members.length)
					{
						if (isTouchOverMenuItem(touch, grpMenuShit.members[i]))
						{
							touchPressedIndex = i;
							break;
						}
					}
				}
			}
			else if (touch.justReleased && touch.touchPointID == touchPressedID)
			{
				if (touchPressedSettings)
				{
					if (pauseOptionsIcon != null && pauseOptionsIcon.visible && touch.overlaps(pauseOptionsIcon, menuCamera))
						openPauseOptions();
				}
				else if (touchPressedIndex >= 0 && touchPressedIndex < grpMenuShit.members.length)
				{
					var index:Int = touchPressedIndex;
					if (isTouchOverMenuItem(touch, grpMenuShit.members[index]))
					{
						if (curSelected == index)
							onAccept(menuItems[index]);
						else
							changeSelection(index - curSelected, true);
					}
				}

				touchPressedSettings = false;
				touchPressedIndex = -1;
				touchPressedID = -1;
			}
		}
		#end
	}

	function openPauseOptions():Void
	{
		if (isClosing || cantUnpause > 0 || inVid)
			return;

		if (pauseOptionsIcon == null || !pauseOptionsIcon.exists)
			return;

		isClosing = true;
		FlxTween.cancelTweensOf(pauseOptionsIcon);
		FlxTween.tween(pauseOptionsIcon, {alpha: 0}, 0.22, {
			ease: FlxEase.quartOut,
			onComplete: function(tween:FlxTween)
			{
				if (!isClosing)
					return;

				// Prevent PlayState.closeSubState() from resuming gameplay audio
				// while this pause menu is being replaced by Options.
				if (PlayState.instance != null)
				{
					PlayState.instance.leavingToOptions = true;
					PlayState.instance.finishPauseAudioFade();
					PlayState.instance.vocals.pause();
					PlayState.instance.opponentVocals.pause();
				}
				if (FlxG.sound != null && FlxG.sound.music != null)
					FlxG.sound.music.pause();
				if (pauseMusic != null)
					pauseMusic.stop();

				options.OptionsState.onPlayState = true;
				MusicBeatState.switchState(new options.OptionsState());
			}
		});
	}

	var metadataRotationTween:FlxTween;
	var lyricsMetadataRotationTween:FlxTween;

	function startMetadataRotation(metadataText:FlxText, artist:String, charter:String, showArtist:Bool):Void
	{
		metadataRotationTween = FlxTween.tween(metadataText, {alpha: 0}, 0.75, {
			ease: FlxEase.quartOut,
			startDelay: 15.0,
			onComplete: function(tween:FlxTween)
			{
				if (metadataText == null) return;
				var nextArtist:Bool = !showArtist;
				metadataText.text = (nextArtist ? 'Artist: ' + artist : 'Charter: ' + charter);
				metadataText.updateHitbox();
				metadataText.x = 20;
				metadataRotationTween = FlxTween.tween(metadataText, {alpha: 1}, 0.75, {
					ease: FlxEase.quartOut,
					onComplete: function(fadeIn:FlxTween)
					{
						startMetadataRotation(metadataText, artist, charter, nextArtist);
					}
				});
			}
		});
	}

	function startLyricsMetadataRotation(metadataText:FlxText, author:String, authorLabel:String, lyricsType:String, showAuthor:Bool):Void
	{
		if (metadataText == null || !metadataText.exists) return;

		lyricsMetadataRotationTween = FlxTween.tween(metadataText, {alpha: 0}, 0.75, {
			ease: FlxEase.quartOut,
			startDelay: 15.0,
			onComplete: function(tween:FlxTween)
			{
				if (metadataText == null || !metadataText.exists) return;
				var nextAuthor:Bool = !showAuthor;
				metadataText.text = nextAuthor ? authorLabel + ': ' + author : 'Type: ' + lyricsType;
				metadataText.updateHitbox();
				metadataText.x = 20;
				lyricsMetadataRotationTween = FlxTween.tween(metadataText, {alpha: 1}, 0.75, {
					ease: FlxEase.quartOut,
					onComplete: function(fadeIn:FlxTween)
					{
						startLyricsMetadataRotation(metadataText, author, authorLabel, lyricsType, nextAuthor);
					}
				});
			}
		});
	}

	function getPauseSong()
	{
		var formattedSongName:String = (songName != null ? Paths.formatToSongPath(songName) : '');
		var formattedPauseMusic:String = Paths.formatToSongPath(ClientPrefs.data.pauseMusic);
		if (formattedSongName == 'none' || (formattedSongName != 'none' && formattedPauseMusic == 'none'))
			return null;

		return (formattedSongName != '') ? formattedSongName : formattedPauseMusic;
	}

	var holdTime:Float = 0;
	var cantUnpause:Float = 0.1;

	override function update(elapsed:Float)
	{
		cantUnpause -= elapsed;
		if (pauseMusic.volume < 0.5)
			pauseMusic.volume += 0.01 * elapsed;

		super.update(elapsed);

		if (PlayState.instance != null)
			PlayState.instance.updatePauseAudioFade(elapsed);

		if (isClosing)
			return;

		if (controls.BACK)
		{
			closeWithFade(RESUME);
			return;
		}

		if (FlxG.keys.justPressed.F5)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			PlayState.nextReloadAll = true;
			MusicBeatState.resetState();
		}

		updateSkipTextStuff();
		handlePauseTouch();
		if (controls.UI_UP_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			changeSelection(-1, true);
		}
		if (controls.UI_DOWN_P)
		{
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			changeSelection(1, true);
		}

		var daSelected:String = menuItems[curSelected];
		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad != null)
			touchPad.visible = daSelected == 'Skip Time';
		#end

		switch (daSelected)
		{
			case 'Skip Time':
				if (controls.UI_LEFT_P)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
					curTime -= 1000;
					holdTime = 0;
				}
				if (controls.UI_RIGHT_P)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
					curTime += 1000;
					holdTime = 0;
				}
				if (controls.ACCEPT)
					onAccept(daSelected);

				if (controls.UI_LEFT || controls.UI_RIGHT)
				{
					holdTime += elapsed;
					if (holdTime > 0.5)
					{
						curTime += 45000 * elapsed * (controls.UI_LEFT ? -1 : 1);
					}

					if (curTime >= FlxG.sound.music.length)
						curTime -= FlxG.sound.music.length;
					else if (curTime < 0)
						curTime += FlxG.sound.music.length;
					updateSkipTimeText();
				}
			default:
				if (controls.ACCEPT)
					onAccept(daSelected);
		}

	}

	function onAccept(selectedOption:String)
	{
		if (cantUnpause <= 0)
		{
			if (selectedOption == 'Charting Options' && PlayState.chartingMode)
			{
				inChartingMenu = true;
				menuItems = chartingMenuItems;
				deleteSkipTimeText();
				regenMenu();
				return;
			}
			if (inChartingMenu && selectedOption == 'BACK')
			{
				inChartingMenu = false;
				menuItems = menuItemsOG;
				deleteSkipTimeText();
				regenMenu();
				return;
			}
		}
		if (cantUnpause <= 0)
		{
			if (menuItems == difficultyChoices)
			{
				if (selectedOption == 'BACK')
				{
					menuItems = menuItemsOG;
					regenMenu();
					return;
				}

				if (curSelected < 0 || curSelected >= difficultyChoices.length
					|| curSelected >= difficultyChoiceIndices.length || difficultyChoiceIndices.length <= 1
					|| selectedOption != difficultyChoices[curSelected])
					return;

				var selectedDifficultyIndex:Int = difficultyChoiceIndices[curSelected];
				if (selectedDifficultyIndex < 0 || selectedDifficultyIndex >= Difficulty.list.length)
				{
					menuItems = menuItemsOG;
					regenMenu();
					return;
				}

				var selectedDifficultyName:String = Difficulty.getString(selectedDifficultyIndex, false);
				// Revalidate at confirmation time; hiding an option is not the only guard.
				if (PlayState.isStoryMode && !Difficulty.defaultList.contains(selectedDifficultyName))
				{
					menuItems = menuItemsOG;
					regenMenu();
					return;
				}

				if (selectedDifficultyIndex == PlayState.storyDifficulty)
					return;

				var songLowercase:String = Paths.formatToSongPath(PlayState.SONG.song);
				var useErect = FreeplayMeta.getMeta(songLowercase).allowErectVariants;
				if(useErect){
					if(songLowercase.endsWith("-erect") && selectedDifficultyName != "Erect" && selectedDifficultyName != "Nightmare"){
						songLowercase = songLowercase.substring(0,songLowercase.length-"-erect".length);
					}
					else if(!songLowercase.endsWith("-erect") && (selectedDifficultyName == "Erect" || selectedDifficultyName == "Nightmare")){
						songLowercase = songLowercase+"-erect";
					}
				}

				var poop:String = Highscore.formatSong(songLowercase, selectedDifficultyIndex);
				try
				{
					if (difficultyChoices.contains(selectedOption))
					{
						Song.loadFromJson(poop, songLowercase);
						PlayState.storyDifficulty = selectedDifficultyIndex;
						MusicBeatState.resetState();
						FlxG.sound.music.volume = 0;
						PlayState.changedDifficulty = true;
						PlayState.chartingMode = false;
						return;
					}
				}
				catch (e:haxe.Exception)
				{
					trace('ERROR! ${e.message}');

					var errorStr:String = e.message;
					if (errorStr.startsWith('[lime.utils.Assets] ERROR:'))
						errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length - 1);
					else
						errorStr += '\n\n' + e.stack;

					missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
					missingText.screenCenter(Y);
					missingText.visible = true;
					missingTextBG.visible = true;
					FlxG.sound.play(Paths.sound('cancelMenu'));

					return;
				}

				menuItems = menuItemsOG;
				regenMenu();
			}

			switch (selectedOption)
			{
				case "Resume":
					CacheSystem.clearUnusedMemory();
					closeWithFade(RESUME);
				case 'Change Difficulty':
					menuItems = difficultyChoices;
					deleteSkipTimeText();
					regenMenu();
				case 'Toggle Practice Mode':
					PlayState.instance.practiceMode = !PlayState.instance.practiceMode;
					PlayState.changedDifficulty = true;
					updatePauseModeIndicators();
				case "Restart Song":
					restartSong();
				case 'Chart Editor':
					PlayState.instance.openChartEditor();
				case "Leave Charting Mode":
					restartSong();
					PlayState.chartingMode = false;
				case 'Skip Time':
					if (curTime < Conductor.songPosition)
					{
						PlayState.startOnTime = curTime;
						restartSong(true);
					}
					else
					{
						if (curTime != Conductor.songPosition)
						{
							PlayState.instance.clearNotesBefore(curTime);
							PlayState.instance.setSongTime(curTime);
						}
						close();
					}
				case 'End Song':
					close();
					PlayState.instance.notes.clear();
					PlayState.instance.unspawnNotes = [];
					PlayState.instance.finishSong(true);
				case 'Toggle Botplay':
					PlayState.instance.cpuControlled = !PlayState.instance.cpuControlled;
					PlayState.changedDifficulty = true;
					PlayState.instance.botplayTxt.visible = false;
					PlayState.instance.botplayTxt.alpha = 1;
					PlayState.instance.botplaySine = 0;
					updatePauseModeIndicators();
				case "Exit to menu":
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
					PlayState.deathCounter = 0;
					PlayState.seenCutscene = false;

					PlayState.instance.canResync = false;
					// ! not yet
					// Mods.loadTopMod();
					if (PlayState.isStoryMode)
					{
						PlayState.storyPlaylist = [];
						openSubState(new StickerSubState(null, (sticker) -> new StoryMenuState(sticker)));
					}
					else
					{
						openSubState(new StickerSubState(null, (sticker) -> FreeplayState.build(null, sticker)));
					}
					PlayState.changedDifficulty = false;
					PlayState.chartingMode = false;
					FlxG.camera.followLerp = 0;
				default:
					if (selectedOption == cutscene_skipTxt)
					{
						closeWithFade(SKIP);
					}
					else if (selectedOption == cutscene_resetTxt)
					{
						if (cutscene_hardReset)
							restartSong();
						else
						{
							closeWithFade(RESTART);
						}
					}
			}
		}
	}

	function closeWithFade(action:PauseSpecialAction):Void
	{
		if (isClosing)
			return;

		isClosing = true;
		specialAction = action;

		if (PlayState.instance != null)
			PlayState.instance.persistentDraw = true;

		if (pauseBackground == null)
		{
			close();
			return;
		}

		FlxTween.cancelTweensOf(pauseBackground);
		if (grpMenuShit != null)
		{
			for (item in grpMenuShit.members)
			{
				FlxTween.cancelTweensOf(item);
				FlxTween.tween(item, {alpha: 0, x: item.x - 20}, 0.22, {ease: FlxEase.quartInOut});
			}
		}
		if (action == RESUME && pauseOptionsIcon != null && pauseOptionsIcon.exists)
		{
			FlxTween.cancelTweensOf(pauseOptionsIcon);
			FlxTween.tween(pauseOptionsIcon, {y: -pauseOptionsIcon.height - 12, alpha: 0}, 0.3, {ease: FlxEase.quartInOut});
		}
		FlxTween.tween(pauseBackground, {alpha: 0}, 0.3, {
			ease: FlxEase.quartInOut,
			onComplete: function(tween:FlxTween)
			{
				close();
			}
		});
	}

	override function close()
	{
		if (PlayState.instance != null)
			PlayState.instance.persistentDraw = true;
		super.close();
	}

	function deleteSkipTimeText()
	{
		if (skipTimeText != null)
		{
			skipTimeText.kill();
			remove(skipTimeText);
			skipTimeText.destroy();
		}
		skipTimeText = null;
		skipTimeTracker = null;
	}

	public static function restartSong(noTrans:Bool = false)
	{
		PlayState.instance.paused = true; // For lua
		FlxG.sound.music.volume = 0;
		PlayState.instance.vocals.volume = 0;

		if (noTrans)
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
		}
		MusicBeatState.resetState();
	}

	override function destroy()
	{
		if (metadataRotationTween != null)
		{
			metadataRotationTween.cancel();
			metadataRotationTween = null;
		}
		if (lyricsMetadataRotationTween != null)
		{
			lyricsMetadataRotationTween.cancel();
			lyricsMetadataRotationTween = null;
		}

		if (members != null)
			for (member in members)
				if (member != null)
					FlxTween.cancelTweensOf(member);

		if (grpMenuShit != null)
			for (item in grpMenuShit.members)
				if (item != null)
					FlxTween.cancelTweensOf(item);

		controls.isInSubstate = false;
		if (pauseMusic != null)
			pauseMusic.destroy();
		super.destroy();
	}

	function changeSelection(delta:Float, usePrecision:Bool = false)
	{
		var previousSelection:Int = curSelected;
		if (usePrecision)
		{
			if(delta != 0) FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected = FlxMath.wrap(curSelected + Std.int(delta), 0, menuItems.length - 1);
			curSelectedPartial = curSelected;
		}
		else
		{
			curSelectedPartial = FlxMath.bound(curSelectedPartial + delta, 0, menuItems.length - 1);
			var nextSelection:Int = Math.round(curSelectedPartial);
			if (curSelected != nextSelection)
				FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
			curSelected = nextSelection;
			curSelectedPartial = curSelected;
		}
		for (num => item in grpMenuShit.members)
		{
			item.targetY = num;
			item.alpha = 0.6;
			#if TOUCH_CONTROLS_ALLOWED
			if (num == curSelected && curSelected != previousSelection)
			{
				FlxTween.cancelTweensOf(item);
				var pauseMenuXOffset:Float = (FlxG.width / FlxG.height <= 1.9) ? 24 : 0;
				item.x = 165 - pauseMenuXOffset;
				FlxTween.tween(item, {x: 150 - pauseMenuXOffset}, 0.2, {ease: FlxEase.backInOut});
			}
			#end
			if (num == curSelected)
			{
				item.alpha = 1;
				if (item == skipTimeTracker)
				{
					curTime = Math.max(0, Conductor.songPosition);
					updateSkipTimeText();
				}
			}
		}
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function regenMenu():Void
	{
		for (i in 0...grpMenuShit.members.length)
		{
			var obj:Alphabet = grpMenuShit.members[0];
			FlxTween.cancelTweensOf(obj);
			obj.kill();
			grpMenuShit.remove(obj, true);
			obj.destroy();
		}
		var cutoutSize = MobileScaleMode.gameCutoutSize.x / 2;
		#if TOUCH_CONTROLS_ALLOWED
		var menuAreaHeight:Float = FlxG.height * 0.66;
		pauseMenuSpacing = 105;
		var pauseMenuXOffset:Float = (FlxG.width / FlxG.height <= 1.9) ? 24 : 0;
		var menuStartX:Float = 150 - pauseMenuXOffset;
		var menuBottomAnchor:Float = menuAreaHeight + 115;
		var hasMoreThanFourDifficulties:Bool = menuItems == difficultyChoices && difficultyChoiceIndices.length > 4;
		var menuAnchorCount:Int = hasMoreThanFourDifficulties ? menuItems.length : (menuItems == difficultyChoices ? menuItemsOG.length : menuItems.length);
		var menuStartY:Float = menuBottomAnchor - (menuAnchorCount - 1) * pauseMenuSpacing;
		#else
		pauseMenuSpacing = 120;
		var menuStartX:Float = Math.max(90, cutoutSize + 90);
		var menuStartY:Float = 320;
		#end
		for (num => str in menuItems)
		{
			var item = new Alphabet(menuStartX, menuStartY, Language.getPhrase('pause_$str', str), true);
			item.isMenuItem = true;
			#if TOUCH_CONTROLS_ALLOWED
			item.distancePerItem.y = pauseMenuSpacing / 1.3;

			#end
			#if TOUCH_CONTROLS_ALLOWED
			item.changeX = false;
			item.x = 110 - pauseMenuXOffset;
			item.alpha = 0;
			FlxTween.tween(item, {x: 150 - pauseMenuXOffset, alpha: num == 0 ? 1 : 0.6}, 0.32, {ease: FlxEase.expoOut, startDelay: num * 0.035});
			#end
			item.targetY = num;
			grpMenuShit.add(item);

			if (str == 'Skip Time')
			{
				skipTimeText = new FlxText(0, 0, 0, '', 64);
				skipTimeText.setFormat(Paths.font("vcr.ttf"), 64, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				skipTimeText.scrollFactor.set();
				skipTimeText.borderSize = 2;
				skipTimeTracker = item;
				add(skipTimeText);

				updateSkipTextStuff();
				updateSkipTimeText();
			}
		}
		curSelected = 0;
		changeSelection(0, true);
		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad != null)
			touchPad.visible = menuItems[curSelected] == 'Skip Time';
		#end
	}

	function updateSkipTextStuff()
	{
		if (skipTimeText == null || skipTimeTracker == null)
			return;

		skipTimeText.x = skipTimeTracker.x + skipTimeTracker.width + 60;
		skipTimeText.y = skipTimeTracker.y;
		skipTimeText.visible = (skipTimeTracker.alpha >= 1);
	}

	function updateSkipTimeText()
		skipTimeText.text = FlxStringUtil.formatTime(Math.max(0, Math.floor(curTime / 1000)), false)
			+ ' / '
			+ FlxStringUtil.formatTime(Math.max(0, Math.floor(FlxG.sound.music.length / 1000)), false);
}

enum PauseSpecialAction
{
	NOTHING;
	RESTART;
	SKIP;
	RESUME;
}

enum PauseType
{
	VIDEO;
	CUTSCENE;
	DIALOGUE;
}
