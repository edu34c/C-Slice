package substates;

import mikolka.funkin.custom.mobile.MobileScaleMode;
import mikolka.vslice.freeplay.FreeplayState;
import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.util.FlxStringUtil;
import flixel.addons.transition.FlxTransitionableState;
import mikolka.vslice.StickerSubState;
import flixel.input.touch.FlxTouch;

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
	var difficultyChoices = [];
	var curSelected:Int = 0;
	var curSelectedPartial:Float = 0;
	var pauseMenuSpacing:Float = 105;
	var touchPressedIndex:Int = -1;
	var touchPressedID:Int = -1;
	var skipTimeTouchActive:Bool = false;
	var skipTimeTouchStartX:Float = 0;
	var skipTimeTapPending:Bool = false;
	var skipTimeTapTimer:Float = 0;

	var pauseMusic:FlxSound;
	var practiceText:FlxText;
	var botplayText:FlxText;
	var pauseMetadataSongY:Float = 0;
	var pauseMetadataLineSpacing:Float = 29;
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
		if (Difficulty.list.length < 2)
			menuItemsOG.remove('Change Difficulty'); // No need to change difficulty if there is only one!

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

		for (i in 0...Difficulty.list.length)
		{
			var diff:String = Difficulty.getString(i);
			difficultyChoices.push(diff);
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

		var levelInfo:FlxText = new FlxText(20, FlxG.height - 140, 0, PlayState.SONG.song, 32);
		levelInfo.scrollFactor.set();
		levelInfo.setFormat(Paths.font("vcr.ttf"), 24);
		levelInfo.scale.set(1, 1);
		levelInfo.updateHitbox();
		add(levelInfo);

		var rawArtist:Dynamic = PlayState.SONG != null ? Reflect.field(PlayState.SONG, 'artist') : null;
		var rawCharter:Dynamic = PlayState.SONG != null ? Reflect.field(PlayState.SONG, 'charter') : null;
		var artist:String = Std.isOfType(rawArtist, String) ? cast rawArtist : '';
		var charter:String = Std.isOfType(rawCharter, String) ? cast rawCharter : '';
		var hasArtist:Bool = !~/^\s*$/.match(artist);
		var hasCharter:Bool = !~/^\s*$/.match(charter);
		var metadataLineSpacing:Float = 32;
		var metadataBottom:Float = 24;
		var metadataSongY:Float = FlxG.height - metadataBottom - metadataLineSpacing * 4;
		levelInfo.y = metadataSongY;
		var difficultyY:Float = metadataSongY + metadataLineSpacing * 2;
		var ballsY:Float = metadataSongY + metadataLineSpacing * 3;
		var metadataText:FlxText = new FlxText(20, metadataSongY + metadataLineSpacing, 0, 'Artist: ' + (hasArtist ? artist : 'Unknown'), 32);
		metadataText.scrollFactor.set();
		metadataText.setFormat(Paths.font('vcr.ttf'), 32);
		metadataText.scale.set(1.2, 1.2);
		metadataText.updateHitbox();
		metadataText.alpha = 0;
		metadataText.x = FlxG.width - (metadataText.width + 32);
		add(metadataText);
		FlxTween.tween(metadataText, {alpha: 1, y: metadataText.y + 5}, 0.4, {ease: FlxEase.quartInOut, startDelay: 0.45});
		startMetadataRotation(metadataText, hasArtist ? artist : 'Unknown', hasCharter ? charter : 'Unknown', true);

		var levelDifficulty:FlxText = new FlxText(20, difficultyY, 0,
			Language.getPhrase("pause_difficulty", "Difficulty: {1}", [CoolUtil.FUL(Difficulty.getString())]), 32);
		levelDifficulty.scrollFactor.set();
		levelDifficulty.setFormat(Paths.font('vcr.ttf'), 32);
		levelDifficulty.scale.set(1.2, 1.2);
		levelDifficulty.updateHitbox();
		add(levelDifficulty);

		var ballsTxt = inVid ? Language.getPhrase("pause_branding", '{1} Paused',
			[cutscene_branding]) : Language.getPhrase("blueballed", "{1} Blue Balls", [PlayState.deathCounter]);
		var blueballedTxt:FlxText = new FlxText(20, ballsY, 0, ballsTxt, 32);
		blueballedTxt.scrollFactor.set();
		blueballedTxt.setFormat(Paths.font('vcr.ttf'), 32);
		blueballedTxt.scale.set(1.2, 1.2);
		blueballedTxt.updateHitbox();
		add(blueballedTxt);

		pauseMetadataSongY = metadataSongY;
		pauseMetadataLineSpacing = metadataLineSpacing;

		practiceText = new FlxText(20, metadataSongY - metadataLineSpacing, 0, Language.getPhrase("Practice Mode").toUpperCase(), 32);
		practiceText.scrollFactor.set();
		practiceText.setFormat(Paths.font('vcr.ttf'), 32);
		practiceText.scale.set(1.2, 1.2);
		practiceText.updateHitbox();
		practiceText.visible = PlayState.instance.practiceMode;
		add(practiceText);

		botplayText = new FlxText(20, metadataSongY - metadataLineSpacing, 0, Language.getPhrase("Botplay").toUpperCase(), 32);
		botplayText.scrollFactor.set();
		botplayText.setFormat(Paths.font('vcr.ttf'), 24);
		botplayText.scale.set(1.2, 1.2);
		botplayText.updateHitbox();
		botplayText.visible = PlayState.instance.cpuControlled;
		add(botplayText);
		updatePauseModeIndicators();

		var chartingText:FlxText = new FlxText(20, 15 + 101, 0, Language.getPhrase("Charting Mode").toUpperCase(), 24);
		chartingText.scrollFactor.set();
		chartingText.setFormat(Paths.font('vcr.ttf'), 24);
		chartingText.x = FlxG.width - (chartingText.width + 20);
		chartingText.y = 20;
		chartingText.updateHitbox();
		chartingText.visible = PlayState.chartingMode;
		add(chartingText);

		blueballedTxt.alpha = 0;
		levelDifficulty.alpha = 0;
		levelInfo.alpha = 0;

		var metadataRightMargin:Float = 32;
		levelInfo.x = FlxG.width - (levelInfo.width + metadataRightMargin);
		metadataText.x = FlxG.width - (metadataText.width + metadataRightMargin);
		levelDifficulty.x = FlxG.width - (levelDifficulty.width + metadataRightMargin);
		blueballedTxt.x = FlxG.width - (blueballedTxt.width + metadataRightMargin);
		practiceText.x = FlxG.width - (practiceText.width + metadataRightMargin);
		botplayText.x = FlxG.width - (botplayText.width + metadataRightMargin);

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
		addTouchPad('LEFT_FULL', 'NONE');
		addTouchPadCamera();
		configurePauseTouchPad();


		#end

		super.create();
	}

	function configurePauseTouchPad():Void
	{
		if (touchPad == null)
			return;

		var lowerBy:Float = Math.min(70, Math.max(0,
			FlxG.height - 12 - Math.max(touchPad.buttonLeft.y + touchPad.buttonLeft.height,
				touchPad.buttonRight.y + touchPad.buttonRight.height)));
		lowerPauseTouchButton(touchPad.buttonLeft, lowerBy);
		lowerPauseTouchButton(touchPad.buttonRight, lowerBy);
		touchPad.buttonLeft.visible = false;
		touchPad.buttonRight.visible = false;
		touchPad.buttonLeft.active = false;
		touchPad.buttonRight.active = false;

		touchPad.buttonUp.visible = false;
		touchPad.buttonDown.visible = false;
		touchPad.buttonUp.active = false;
		touchPad.buttonDown.active = false;
		touchPad.buttonUp2.visible = false;
		touchPad.buttonDown2.visible = false;
		touchPad.buttonUp2.active = false;
		touchPad.buttonDown2.active = false;
	}

	function lowerPauseTouchButton(button:mobile.objects.TouchButton, offset:Float):Void
	{
		if (button == null || !button.exists || offset <= 0)
			return;

		button.y += offset;
		if (button.bounds != null)
			button.bounds.y += offset;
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

		var rightMargin:Float = 32;
		practiceText.x = FlxG.width - (practiceText.width + rightMargin);
		botplayText.x = FlxG.width - (botplayText.width + rightMargin);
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
		for (touch in FlxG.touches.list)
		{
			if (touch.justPressed && touchPressedID == -1)
			{
				touchPressedID = touch.touchPointID;
				touchPressedIndex = -1;
				skipTimeTouchActive = false;

				if (skipTimeTracker != null && isTouchOverMenuItem(touch, skipTimeTracker))
				{
					touchPressedIndex = grpMenuShit.members.indexOf(skipTimeTracker);
					skipTimeTouchActive = true;
					skipTimeTouchStartX = touch.viewX;
					if (touchPressedIndex >= 0 && curSelected != touchPressedIndex)
						changeSelection(touchPressedIndex - curSelected, true);
				}
				else for (i in 0...grpMenuShit.members.length)
				{
					if (isTouchOverMenuItem(touch, grpMenuShit.members[i]))
					{
						touchPressedIndex = i;
						break;
					}
				}
			}
			else if (touch.justReleased && touch.touchPointID == touchPressedID)
			{
				if (touchPressedIndex >= 0 && touchPressedIndex < grpMenuShit.members.length)
				{
					var index:Int = touchPressedIndex;
					if (skipTimeTouchActive && menuItems[index] == 'Skip Time')
					{
						var dragX:Float = touch.viewX - skipTimeTouchStartX;
						if (Math.abs(dragX) > 24)
						{
							curTime = FlxMath.bound(curTime + dragX * (1000 / 30), 0, FlxG.sound.music.length);
							updateSkipTimeText();
							skipTimeTapPending = false;
							FlxG.sound.play(Paths.sound('scrollMenu'), 0.25);
						}
						else if (skipTimeTapPending && skipTimeTapTimer > 0)
						{
							skipTimeTapPending = false;
							onAccept('Skip Time');
						}
						else
						{
							skipTimeTapPending = true;
							skipTimeTapTimer = 0.75;
						}
					}
					else if (isTouchOverMenuItem(touch, grpMenuShit.members[index]))
					{
						if (curSelected == index)
							onAccept(menuItems[index]);
						else
							changeSelection(index - curSelected, true);
					}
				}

				touchPressedIndex = -1;
				touchPressedID = -1;
				skipTimeTouchActive = false;
			}
		}
		#end
	}

	var metadataRotationTween:FlxTween;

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
				metadataText.x = FlxG.width - (metadataText.width + 20);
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
		if (skipTimeTapPending)
		{
			skipTimeTapTimer -= elapsed;
			if (skipTimeTapTimer <= 0)
				skipTimeTapPending = false;
		}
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

		#if TOUCH_CONTROLS_ALLOWED
		if (touchPad == null)
		{
			addTouchPad('LEFT_FULL', 'NONE');
			addTouchPadCamera();
			configurePauseTouchPad();
		}
		#end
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
				var songLowercase:String = Paths.formatToSongPath(PlayState.SONG.song);
				var useErect = FreeplayMeta.getMeta(songLowercase).allowErectVariants;
				if(useErect){
					var curDiffText = selectedOption;
					if(songLowercase.endsWith("-erect") && curDiffText != "Erect" && curDiffText != "Nightmare"){
						//not nightmare anymore
						songLowercase = songLowercase.substring(0,songLowercase.length-"-erect".length);
					}
					else if(!songLowercase.endsWith("-erect") && (curDiffText == "Erect" || curDiffText == "Nightmare")){
						//now it's nightmare
						songLowercase = songLowercase+"-erect";
					}
				}
				var poop:String = Highscore.formatSong(songLowercase, curSelected);
				try
				{
					if (menuItems.length - 1 != curSelected && difficultyChoices.contains(selectedOption))
					{
						Song.loadFromJson(poop, songLowercase);
						PlayState.storyDifficulty = curSelected;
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
						errorStr = 'Missing file: ' + errorStr.substring(errorStr.indexOf(songLowercase), errorStr.length - 1); // Missing chart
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
			metadataRotationTween.cancel();
		controls.isInSubstate = false;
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
				item.x = 165;
				FlxTween.tween(item, {x: 150}, 0.2, {ease: FlxEase.backInOut});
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
		pauseMenuSpacing = Math.min(105, Math.max(42, menuAreaHeight / Math.max(menuItems.length - 1, 1)));
		var menuStartX:Float = 150;
		var menuStartY:Float = Math.max(150, (menuAreaHeight - ((menuItems.length - 1) * pauseMenuSpacing)) * 0.5 + 100);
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
			item.x = 110;
			item.alpha = 0;
			FlxTween.tween(item, {x: 150, alpha: num == 0 ? 1 : 0.6}, 0.32, {ease: FlxEase.expoOut, startDelay: num * 0.035});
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
