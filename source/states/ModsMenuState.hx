package states;

import openfl.display.BitmapData;
import objects.Alphabet;
import StringTools as HaxeStringTools;
import backend.ui.PsychUIInputText;
import backend.Mods;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSpriteUtil;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import options.ModSettingsSubState;
import mikolka.vslice.ui.title.TitleState;
import mikolka.funkin.custom.mobile.MobileScaleMode;

class ModsMenuState extends MusicBeatState
{
	var bg:FlxSprite;
	var modsList:ModsList = null;
	public static var modsGroup:FlxTypedGroup<ModItem>;
	public static var curSelectedMod:Int = 0;

	var searchBg:FlxSprite;
	var searchInput:PsychUIInputText;
	var searchPrompt:FlxText;
	var noModsTxt:FlxText;
	var noResultsTxt:FlxText;

	var focusGroup:FlxSpriteGroup;
	var focusPanel:FlxSprite;
	var icon:FlxSprite;
	var promotionIcon:FlxSprite;
	var modName:Alphabet;
	var modDesc:FlxText;
	var modStatusBg:FlxSprite;
	var modStatusText:FlxText;
	var modRestartText:FlxText;

	var actionsBg:FlxSprite;
	var settingsButton:MenuButton;
	var toggleButton:MenuButton;
	var bulkButton:MenuButton;
	var reloadButton:MenuButton;
	var buttons:Array<MenuButton> = [];

	var filteredMods:Array<Int> = [];
	var selectedFilterIndex:Int = 0;
	var hoveringOnMods:Bool = true;
	var curSelectedButton:Int = 0;
	var _lastControllerMode:Bool = false;
	var startMod:String = null;
	var exiting:Bool = false;
	var waitingToRestart:Bool = false;

	var layoutX:Float = 0;
	var panelWidth:Int = 900;
	var searchY:Float = 28;
	var searchHeight:Float = 48;
	var focusBaseY:Float = 88;
	var focusHeight:Int = 220;
	var actionsY:Float = 0;
	var actionsX:Float = 0;
	var actionsWidth:Int = 760;
	var carouselStartY:Float = 0;

	var nextAttempt:Float = 1;
	var noModsSine:Float = 0;
	var swipeTracking:Bool = false;
	var swipeStartY:Float = 0;
	var swipeStartX:Float = 0;
	var swipeDragOffset:Float = 0;
	var swipeCandidatePosition:Int = -1;
	var swipeConsumed:Bool = false;
	var lastSearchText:String = "";

	public function new(startMod:String = null, restartPending:Bool = false)
	{
		this.startMod = startMod;
		this.waitingToRestart = restartPending;
		super();
	}

	override function create()
	{
		var daButton:String = controls.mobileC ? "B" : "BACKSPACE";
		var cutoutWidth:Float = MobileScaleMode.gameCutoutSize.x / 1.5;

		CacheSystem.clearStoredMemory();
		CacheSystem.clearUnusedMemory();
		persistentUpdate = false;

		modsList = Mods.parseList();
		Mods.loadTopMod();
		exiting = false;

		bg = new FlxSprite().loadGraphic(Paths.image("menuDesat"));
		bg.color = 0xFF665AFF;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		var availableWidth:Float = FlxG.width - (cutoutWidth * 2) - 48;
		panelWidth = Std.int(Math.min(960, availableWidth));
		if (panelWidth < 420)
			panelWidth = Std.int(Math.max(320, FlxG.width - 40));
		layoutX = (FlxG.width - panelWidth) * 0.5;

		focusBaseY = searchY + searchHeight + 30;
		actionsY = FlxG.height - 154;
		actionsWidth = Std.int(Math.min(780, panelWidth - 48));
		actionsX = (FlxG.width - actionsWidth) * 0.5;
		focusHeight = Std.int(Math.min(220, Math.max(190, actionsY - focusBaseY - 210)));
		carouselStartY = focusBaseY + focusHeight - 28;

		modsGroup = new FlxTypedGroup<ModItem>();
		for (i => modFolder in modsList.all)
		{
			if (startMod == modFolder)
				curSelectedMod = i;

			var item = new ModItem(modFolder, panelWidth - 16);
			setItemEnabledVisual(item, !modsList.disabled.contains(modFolder));
			modsGroup.add(item);
		}
		add(modsGroup);

		searchBg = FlxSpriteUtil.drawRoundRect(new FlxSprite(layoutX, searchY)
			.makeGraphic(panelWidth, Std.int(searchHeight), FlxColor.TRANSPARENT),
			0, 0, panelWidth, Std.int(searchHeight), 18, 18, FlxColor.BLACK);
		searchBg.alpha = 0.72;
		add(searchBg);

		var searchIcon = new FlxText(layoutX + 15, searchY + 12, 28, ">", 20);
		searchIcon.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER);
		add(searchIcon);

		searchInput = new PsychUIInputText(layoutX + 48, searchY + 9, panelWidth - 66, "", 18);
		searchInput.maxLength = 64;
		searchInput.bg.alpha = 0;
		searchInput.behindText.alpha = 0;
		searchInput.textObj.color = FlxColor.WHITE;
		searchInput.textObj.font = Paths.font("vcr.ttf");
		searchInput.textObj.size = 18;
		searchInput.caret.color = FlxColor.WHITE;
		searchInput.onChange = function(oldText:String, newText:String)
		{
			applySearch(newText);
		};
		add(searchInput);

		searchPrompt = new FlxText(layoutX + 50, searchY + 14, panelWidth - 80, "SEARCH MODS...", 16);
		searchPrompt.setFormat(Paths.font("vcr.ttf"), 16, 0xFFAAAAAA, LEFT);
		searchPrompt.scrollFactor.set();
		add(searchPrompt);

		focusGroup = new FlxSpriteGroup(layoutX, focusBaseY);
		focusPanel = FlxSpriteUtil.drawRoundRect(new FlxSprite(0, 0)
			.makeGraphic(panelWidth, focusHeight, FlxColor.TRANSPARENT),
			0, 0, panelWidth, focusHeight, 22, 22, FlxColor.BLACK);
		focusPanel.alpha = 0.82;
		focusGroup.add(focusPanel);

		icon = new FlxSprite(22, Std.int((focusHeight - 150) * 0.5));
		icon.antialiasing = ClientPrefs.data.antialiasing;
		focusGroup.add(icon);

		modName = new Alphabet(188, 22, "", true);
		modName.setScale(0.40);
		focusGroup.add(modName);

		modStatusBg = FlxSpriteUtil.drawRoundRect(new FlxSprite(panelWidth - 154, 18)
			.makeGraphic(132, 34, FlxColor.TRANSPARENT),
			0, 0, 132, 34, 13, 13, FlxColor.GREEN);
		modStatusBg.alpha = 0.9;
		focusGroup.add(modStatusBg);

		modStatusText = new FlxText(panelWidth - 154, 26, 132, "", 15);
		modStatusText.setFormat(Paths.font("vcr.ttf"), 15, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		modStatusText.borderSize = 1;
		focusGroup.add(modStatusText);

		modDesc = new FlxText(188, 78, panelWidth - 216, "", 18);
		modDesc.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT);
		modDesc.wordWrap = true;
		focusGroup.add(modDesc);

		modRestartText = new FlxText(188, focusHeight - 28, panelWidth - 210, "", 12);
		modRestartText.setFormat(Paths.font("vcr.ttf"), 12, 0xFFCCCCCC, RIGHT);
		focusGroup.add(modRestartText);
		add(focusGroup);

		// Separate top-level sprite for the cover transition. Keeping it outside
		// focusGroup prevents parent movement from adding a second offset.
		promotionIcon = new FlxSprite();
		promotionIcon.visible = false;
		add(promotionIcon);

		noModsTxt = new FlxText(layoutX + 20, focusBaseY + 70, panelWidth - 40,
			Language.getPhrase("no_mods_installed", "NO MODS INSTALLED\nPRESS {1} TO EXIT OR INSTALL A MOD", [daButton]), 30);
		noModsTxt.setFormat(Paths.font("vcr.ttf"), 30, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		noModsTxt.borderSize = 2;
		noModsTxt.visible = false;
		add(noModsTxt);

		noResultsTxt = new FlxText(layoutX + 20, focusBaseY + 70, panelWidth - 40,
			"NO MODS MATCH YOUR SEARCH", 28);
		noResultsTxt.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		noResultsTxt.borderSize = 2;
		noResultsTxt.visible = false;
		add(noResultsTxt);

		actionsBg = FlxSpriteUtil.drawRoundRect(new FlxSprite(actionsX, actionsY)
			.makeGraphic(actionsWidth, 108, FlxColor.TRANSPARENT),
			0, 0, actionsWidth, 108, 19, 19, FlxColor.BLACK);
		actionsBg.alpha = 0.78;
		add(actionsBg);

		var actionTitle = new Alphabet(actionsX + 16, actionsY + 7, "MOD ACTIONS", true);
		actionTitle.setScale(0.20);
		actionTitle.alpha = 0.72;
		add(actionTitle);

		var innerPad:Int = 16;
		var buttonGap:Int = 10;
		var buttonWidth:Int = Std.int((actionsWidth - (innerPad * 2) - (buttonGap * 3)) / 4);
		var buttonHeight:Int = 66;
		var buttonY:Float = actionsY + 30;
		var buttonX:Float = actionsX + innerPad;

		settingsButton = new MenuButton(buttonX, buttonY, buttonWidth, buttonHeight, null, function()
		{
			var current = getSelectedMod();
			if (current != null && current.settings != null && current.settings.length > 0)
				openSubState(new ModSettingsSubState(current.settings, current.folder, current.name));
		}, 3);
		add(settingsButton);
		buttons.push(settingsButton);

		toggleButton = new MenuButton(buttonX + (buttonWidth + buttonGap), buttonY, buttonWidth, buttonHeight, null, toggleSelectedMod, 4);
		toggleButton.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				toggleButton.bg.color = isSelectedModEnabled() ? FlxColor.GREEN : 0xFFFF6666;
		};
		add(toggleButton);
		buttons.push(toggleButton);

		bulkButton = new MenuButton(buttonX + ((buttonWidth + buttonGap) * 2), buttonY, buttonWidth, buttonHeight, "TOGGLE ALL MODS", toggleAllMods, -1, true);
		bulkButton.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				bulkButton.bg.color = modsList.disabled.length > 0 ? FlxColor.GREEN : 0xFFFF6666;
		};
		add(bulkButton);
		buttons.push(bulkButton);

		reloadButton = new MenuButton(buttonX + ((buttonWidth + buttonGap) * 3), buttonY, buttonWidth, buttonHeight, "RELOAD", reload, -1, true);
		add(reloadButton);
		buttons.push(reloadButton);

		var bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
		bottomBG.alpha = 0.55;
		add(bottomBG);

		var bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width,
			Language.getPhrase("mods_leave", "Press {1} To Leave", [daButton]), 16);
		bottomText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER);
		bottomText.scrollFactor.set();
		add(bottomText);

		_lastControllerMode = controls.controllerMode;
		applySearch("");
		checkToggleButtons();

		if (modsList.all.length < 1)
		{
			focusGroup.visible = false;
			noModsTxt.visible = true;
			settingsButton.enabled = false;
			toggleButton.enabled = false;
			bulkButton.enabled = false;
		}

		#if TOUCH_CONTROLS_ALLOWED
		addTouchPad("UP_DOWN", "B");
		touchPad.y -= 215;
		if (controls.mobileC)
			touchPad.alpha = 0.3;
		#end

		super.create();
	}

	override function update(elapsed:Float)
	{
		if (searchInput != null)
		{
			searchPrompt.visible = (searchInput.text == null || searchInput.text.length == 0) && PsychUIInputText.focusOn != searchInput;
		}

		var searchFocused:Bool = searchInput != null && PsychUIInputText.focusOn == searchInput;
		if (searchFocused && controls.BACK)
		{
			PsychUIInputText.focusOn = null;
			FlxG.stage.window.textInputEnabled = false;
			searchFocused = true;
		}

		if (!searchFocused && controls.BACK && !hoveringOnMods)
		{
			hoveringOnMods = true;
			clearButtonFocus();
		}
		else if (!searchFocused && controls.BACK && hoveringOnMods && !exiting)
		{
			leaveMenu();
			return;
		}

		if (Math.abs(FlxG.mouse.deltaX) > 10 || Math.abs(FlxG.mouse.deltaY) > 10)
		{
			controls.controllerMode = false;
			if (!FlxG.mouse.visible)
				FlxG.mouse.visible = true;
		}

		if (controls.controllerMode != _lastControllerMode)
		{
			if (controls.controllerMode)
				FlxG.mouse.visible = false;
			_lastControllerMode = controls.controllerMode;
		}

		if (modsList.all.length > 0)
		{
			if (!searchFocused)
			{
				if (hoveringOnMods)
				{
					var shiftMult:Int = (FlxG.keys.pressed.SHIFT
						|| FlxG.gamepads.anyPressed(LEFT_SHOULDER)
						|| FlxG.gamepads.anyPressed(RIGHT_SHOULDER)) ? 4 : 1;

					if (controls.UI_DOWN_P)
						changeSelectedMod(shiftMult);
					else if (controls.UI_UP_P)
						changeSelectedMod(-shiftMult);
					else if (FlxG.mouse.wheel != 0 && FlxG.mouse.y > searchY + searchHeight && FlxG.mouse.y < actionsY)
						changeSelectedMod(-FlxG.mouse.wheel * shiftMult);
					else if (FlxG.keys.justPressed.HOME)
						moveModToPosition(0);
					else if (FlxG.keys.justPressed.END)
						moveModToPosition(modsList.all.length - 1);
					else if (controls.UI_RIGHT_P)
					{
						hoveringOnMods = false;
						curSelectedButton = 0;
						updateButtonFocus();
					}
				}
				else
				{
					if (controls.UI_LEFT_P)
					{
						if (curSelectedButton <= 0)
						{
							hoveringOnMods = true;
							clearButtonFocus();
						}
						else
							changeSelectedButton(-1);
					}
					else if (controls.UI_RIGHT_P)
						changeSelectedButton(1);
					else if (controls.UI_UP_P)
					{
						hoveringOnMods = true;
						clearButtonFocus();
					}
					else if (controls.ACCEPT)
					{
						var button = getButton();
						if (button != null && button.onClick != null && button.enabled)
							button.onClick();
					}
				}
			}

			if (!searchFocused && FlxG.mouse.justPressed && FlxG.mouse.y >= focusBaseY && FlxG.mouse.y < actionsY)
			{
				swipeTracking = true;
				swipeConsumed = false;
				swipeStartY = FlxG.mouse.y;
				swipeStartX = FlxG.mouse.x;
				swipeDragOffset = 0;
				swipeCandidatePosition = -1;

				// Defer card selection until release so a drag cannot also trigger a tap.
				for (i in 0...modsGroup.members.length)
				{
					var item = modsGroup.members[i];
					if (item != null && item.visible && FlxG.mouse.overlaps(item))
					{
						var filteredPosition = filteredMods.indexOf(i);
						if (filteredPosition >= 0)
							swipeCandidatePosition = filteredPosition;
						break;
					}
				}
			}

			if (swipeTracking && FlxG.mouse.pressed && !searchFocused)
			{
				var deltaY:Float = FlxG.mouse.y - swipeStartY;
				var deltaX:Float = FlxG.mouse.x - swipeStartX;
				if (Math.abs(deltaY) > Math.abs(deltaX) * 1.10 && Math.abs(deltaY) > 8)
				{
					swipeDragOffset = -deltaY / 60;
					swipeDragOffset = FlxMath.bound(swipeDragOffset, -selectedFilterIndex,
						filteredMods.length - selectedFilterIndex - 1);
					if (Math.abs(swipeDragOffset) > 0.08)
					{
						swipeConsumed = true;
						swipeCandidatePosition = -1;
					}
					updateItemPositions(false, swipeDragOffset);
				}
			}

			if (FlxG.mouse.justReleased && swipeTracking)
			{
				var releaseDeltaY:Float = FlxG.mouse.y - swipeStartY;
				var releaseDeltaX:Float = FlxG.mouse.x - swipeStartX;
				var tapThreshold:Float = 12;
				if (!searchFocused && swipeConsumed)
				{
					var snappedPosition:Int = selectedFilterIndex + Math.round(swipeDragOffset);
					swipeDragOffset = 0;
					if (snappedPosition == selectedFilterIndex)
						updateItemPositions(true);
					else
						selectFilteredPosition(snappedPosition, true);
				}
				else if (!searchFocused && swipeCandidatePosition >= 0
					&& Math.abs(releaseDeltaY) < tapThreshold && Math.abs(releaseDeltaX) < tapThreshold)
					selectFilteredPosition(swipeCandidatePosition, true);

				swipeTracking = false;
				swipeConsumed = false;
				swipeDragOffset = 0;
				swipeCandidatePosition = -1;
			}
		}
		else
		{
			if (noModsTxt != null)
			{
				noModsSine += 180 * elapsed;
				noModsTxt.alpha = 0.78 + (Math.sin((Math.PI * noModsSine) / 180) * 0.18);
			}

			nextAttempt -= elapsed;
			if (nextAttempt <= 0)
			{
				nextAttempt = 1;
				@:privateAccess
				Mods.updateModList();
				modsList = Mods.parseList();
				if (modsList.all.length > 0)
				{
					trace("Mod(s) found, rebuilding Mods menu.");
					reload();
				}
			}
		}

		super.update(elapsed);
	}

	function leaveMenu():Void
	{
		if (exiting)
			return;
		exiting = true;
		PsychUIInputText.focusOn = null;
		FlxG.stage.window.textInputEnabled = false;
		saveTxt();
		FlxG.sound.play(Paths.sound("cancelMenu"));

		if (waitingToRestart)
		{
			TitleState.initialized = false;
			TitleState.closedState = false;
			FlxG.sound.music.fadeOut(0.3);
			FlxG.camera.fade(FlxColor.BLACK, 0.5, false, FlxG.resetGame, false);
		}
		else
			MusicBeatState.switchState(new MainMenuState());

		persistentUpdate = false;
		FlxG.autoPause = ClientPrefs.data.autoPause;
		FlxG.mouse.visible = false;
	}

	function applySearch(query:String):Void
	{
		if (modsList == null || modsGroup == null)
			return;

		var oldFolder:String = null;
		var current = getSelectedMod();
		if (current != null)
			oldFolder = current.folder;

		// Use the standard Haxe helper; the project also has a custom mikolka.funkin.utils.StringTools.
		var normalized:String = query == null ? "" : HaxeStringTools.trim(query).toLowerCase();
		filteredMods = [];
		for (i in 0...modsList.all.length)
		{
			var item = modsGroup.members[i];
			if (item == null)
				continue;

			if (normalized.length == 0
				|| item.name.toLowerCase().indexOf(normalized) >= 0
				|| item.folder.toLowerCase().indexOf(normalized) >= 0
				|| item.desc.toLowerCase().indexOf(normalized) >= 0)
				filteredMods.push(i);
		}

		var preservedIndex:Int = -1;
		if (oldFolder != null)
		{
			for (position in 0...filteredMods.length)
			{
				if (modsList.all[filteredMods[position]] == oldFolder)
				{
					preservedIndex = position;
					break;
				}
			}
		}

		if (preservedIndex >= 0)
			selectedFilterIndex = preservedIndex;
		else
			selectedFilterIndex = 0;

		curSelectedMod = filteredMods.length > 0 ? filteredMods[selectedFilterIndex] : -1;
		lastSearchText = normalized;
		updateItemPositions(false);
		updateModDisplayData(false);
	}

	function selectFilteredPosition(position:Int, animate:Bool = false):Void
	{
		if (filteredMods.length < 1)
			return;
		position = Std.int(FlxMath.bound(position, 0, filteredMods.length - 1));
		if (position == selectedFilterIndex && curSelectedMod == filteredMods[position])
			return;

		// Capture the visible thumbnail before it leaves the carousel. Its icon
		// will travel into the large focused slot instead of simply popping there.
		var promotionX:Float = -1;
		var promotionY:Float = -1;
		var promotionScaleX:Float = 0;
		var promotionScaleY:Float = 0;
		var promotedItem:ModItem = modsGroup.members[filteredMods[position]];
		var promotionDistance:Int = position - selectedFilterIndex;
		// The dragged card may already be hidden at the focus edge, but its
		// child layout is still updated there so these coordinates stay current.
		if (animate && promotedItem != null && promotionDistance >= 1 && promotionDistance <= 5)
		{
			promotionX = promotedItem.icon.x;
			promotionY = promotedItem.icon.y;
			promotionScaleX = promotedItem.icon.scale.x;
			promotionScaleY = promotedItem.icon.scale.y;
		}

		selectedFilterIndex = position;
		curSelectedMod = filteredMods[selectedFilterIndex];
		updateItemPositions(true);
		updateModDisplayData(animate, promotionX, promotionY, promotionScaleX, promotionScaleY);
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function changeSelectedMod(add:Int = 0):Void
	{
		if (filteredMods.length < 1)
			return;
		selectFilteredPosition(selectedFilterIndex + add, true);
	}

	function updateItemPositions(animate:Bool = false, dragOffset:Float = 0):Void
	{
		if (modsGroup == null)
			return;

		for (i in 0...modsGroup.members.length)
		{
			var item = modsGroup.members[i];
			if (item == null)
				continue;

			var relativePosition:Float = filteredMods.indexOf(i) - selectedFilterIndex - dragOffset;
			// Keep the card immediately approaching/leaving the focus panel in the
			// layout calculation even while hidden. Its thumbnail position is used
			// as the source of the focus-card promotion animation.
			var wasVisible:Bool = item.visible;
			var shouldShow:Bool = relativePosition > 0.02 && relativePosition <= 4.98;
			var shouldLayout:Bool = relativePosition >= -1.02 && relativePosition <= 4.98;
			item.visible = shouldShow;
			item.active = shouldShow;

			if (!shouldLayout)
			{
				FlxTween.cancelTweensOf(item);
				item.alpha = 0;
				continue;
			}

			var depth:Float = relativePosition - 1;
			var cardWidth:Float = panelWidth - 16;
			// Reduce the thumbnails more decisively deeper in the stack.
			var targetScale:Float = Math.max(0.42, 0.76 - (depth * 0.09));
			// Center the actual scaled card around the panel center, not its left edge.
			var targetX:Float = layoutX + 8 + ((cardWidth * (1 - targetScale)) * 0.5);
			var targetY:Float = carouselStartY + (depth * 60);
			item.selectBg.color = item.bgColor;
			item.selectBg.alpha = 0.82;

			if (!shouldShow)
			{
				FlxTween.cancelTweensOf(item);
				item.alpha = 0;
				item.setCarouselLayout(targetX, targetY, targetScale);
				continue;
			}

			if (animate)
			{
				FlxTween.cancelTweensOf(item);
				if (!wasVisible)
				{
					item.setCarouselLayout(targetX + 10, targetY + 46, targetScale * 0.78);
					item.alpha = 1;
				}
				var cardDelay:Float = Math.max(0, depth) * 0.035;
				FlxTween.tween(item, {x: targetX, y: targetY, visualScale: targetScale, alpha: 1}, 0.62,
					{ease: FlxEase.backOut, startDelay: cardDelay,
					 onUpdate: function(tween:FlxTween) item.applyCarouselLayout()});
			}
			else
			{
				FlxTween.cancelTweensOf(item);
				item.alpha = 1;
				item.setCarouselLayout(targetX, targetY, targetScale);
			}
		}
	}

	function updateModDisplayData(animate:Bool = false, promotionX:Float = -1, promotionY:Float = -1,
		promotionScaleX:Float = 0, promotionScaleY:Float = 0):Void
	{
		var current = getSelectedMod();
		if (current == null)
		{
			FlxTween.cancelTweensOf(focusGroup);
			FlxTween.cancelTweensOf(promotionIcon);
			FlxTween.cancelTweensOf(promotionIcon.scale);
			promotionIcon.visible = false;
			icon.visible = true;
			focusGroup.visible = false;
			noModsTxt.visible = modsList.all.length < 1;
			noResultsTxt.visible = modsList.all.length > 0;
			settingsButton.enabled = false;
			toggleButton.enabled = false;
			bulkButton.enabled = modsList.all.length > 0;
			reloadButton.enabled = true;
			return;
		}

		noModsTxt.visible = false;
		noResultsTxt.visible = false;
		focusGroup.visible = true;

		FlxTween.cancelTweensOf(bg);
		FlxTween.color(bg, 0.45, bg.color, current.bgColor);

		FlxTween.cancelTweensOf(promotionIcon);
		FlxTween.cancelTweensOf(promotionIcon.scale);
		promotionIcon.visible = false;
		icon.visible = true;
		icon.alpha = 1;
		icon.loadGraphic(current.icon.graphic, true, 150, 150);
		icon.antialiasing = current.icon.antialiasing;
		icon.setGraphicSize(145, 145);
		icon.updateHitbox();

		if (current.totalFrames > 0)
		{
			icon.animation.add("icon", [for (i in 0...current.totalFrames) i], current.iconFps);
			var sourceFrame:Int = current.icon.animation.frameIndex;
			var sourceAnimationFrame:Int = current.icon.animation.curAnim != null
				? current.icon.animation.curAnim.curFrame : sourceFrame;
			icon.animation.play("icon", true, false, sourceAnimationFrame);
			// curFrame only changes the animation's internal index. frameIndex
			// applies the matching FlxFrame to the sprite immediately.
			icon.animation.frameIndex = sourceFrame;
		}

		modName.text = current.name;
		var titleScale:Float = current.name.length > 28 ? 0.29 : (current.name.length > 20 ? 0.34 : 0.40);
		modName.setScale(titleScale);
		var titleWidth:Float = modName.letters.length > 0 ? modName.letters[0].rowWidth * modName.scale.x : 0;
		modName.x = layoutX + 188 + ((panelWidth - 360 - titleWidth) * 0.5);
		modName.y = focusBaseY + 22;

		var description:String = current.desc == null ? "" : current.desc;
		if (description.length > 240)
			description = description.substr(0, 237) + "...";
		modDesc.text = description;
		modRestartText.visible = current.mustRestart;
		modRestartText.text = current.mustRestart ? "RESTART REQUIRED AFTER CHANGING THIS MOD" : "";

		var enabled:Bool = !modsList.disabled.contains(current.folder);
		modStatusText.text = enabled ? "ENABLED" : "DISABLED";
		modStatusBg.color = enabled ? FlxColor.GREEN : 0xFFFF6666;
		icon.color = enabled ? FlxColor.WHITE : 0xFFFF7777;
		for (letter in modName.letters)
			letter.color = enabled ? FlxColor.WHITE : 0xFFCCCCCC;

		settingsButton.enabled = current.settings != null && current.settings.length > 0;
		toggleButton.enabled = true;
		bulkButton.enabled = modsList.all.length > 0;
		reloadButton.enabled = true;
		toggleButton.setLabel("TOGGLE THIS MOD");
		toggleButton.bg.color = enabled ? FlxColor.GREEN : 0xFFFF6666;
		checkToggleButtons();

		if (animate)
		{
			FlxTween.cancelTweensOf(focusGroup);
			FlxTween.cancelTweensOf(icon);
			FlxTween.cancelTweensOf(icon.scale);
			FlxTween.cancelTweensOf(promotionIcon);
			FlxTween.cancelTweensOf(promotionIcon.scale);

			var targetIconScaleX:Float = 145 / icon.frameWidth;
			var targetIconScaleY:Float = 145 / icon.frameHeight;
			var targetIconX:Float = layoutX + 22;
			var targetIconY:Float = focusBaseY + (focusHeight - 150) * 0.5;

			// Keep the focus group fixed. Moving its parent while tweening a child
			// applies two coordinate changes and sends the cover outside the panel.
			focusGroup.x = layoutX;
			focusGroup.y = focusBaseY;
			icon.setPosition(targetIconX, targetIconY);
			icon.scale.set(targetIconScaleX, targetIconScaleY);
			icon.updateHitbox();
			icon.visible = true;

			if (promotionX >= 0 && promotionY >= 0 && promotionScaleX > 0 && promotionScaleY > 0)
			{
				// Animate a detached copy from the thumbnail position into the focus slot.
				// This sprite is not a child of focusGroup, so its world coordinates stay stable.
				promotionIcon.loadGraphic(current.icon.graphic, true, 150, 150);
				promotionIcon.antialiasing = current.icon.antialiasing;
				promotionIcon.setGraphicSize(145, 145);
				promotionIcon.updateHitbox();
				if (current.totalFrames > 0)
				{
					promotionIcon.animation.add("icon", [for (i in 0...current.totalFrames) i], current.iconFps);
					var promotionFrame:Int = current.icon.animation.frameIndex;
					promotionIcon.animation.play("icon", true, false, promotionFrame);
					promotionIcon.animation.frameIndex = promotionFrame;
				}
				promotionIcon.color = icon.color;
				promotionIcon.alpha = 1;
				promotionIcon.scale.set(promotionScaleX, promotionScaleY);
				promotionIcon.updateHitbox();

				// Keep the entire promotion path inside the focus panel. The
				// carousel thumbnail may be outside the panel; using that raw
				// world position makes the cover visibly escape during promotion.
				var safeStartX:Float = FlxMath.bound(promotionX, layoutX + 12, layoutX + panelWidth - 157);
				var safeStartY:Float = FlxMath.bound(promotionY, focusBaseY + 12, focusBaseY + focusHeight - 157);
				promotionIcon.setPosition(safeStartX, safeStartY);
				promotionIcon.visible = true;
				icon.visible = false;

				focusGroup.alpha = 0.78;
				FlxTween.tween(promotionIcon, {x: targetIconX, y: targetIconY}, 0.58, {ease: FlxEase.quartOut});
				// backOut overshoots the final scale, which can push the cover
				// beyond the panel edges on tall/wide mod artwork.
				FlxTween.tween(promotionIcon.scale, {x: targetIconScaleX, y: targetIconScaleY}, 0.58,
					{ease: FlxEase.quartOut, onComplete: function(tween:FlxTween)
					{
						promotionIcon.visible = false;
						icon.setPosition(targetIconX, targetIconY);
						icon.scale.set(targetIconScaleX, targetIconScaleY);
						icon.updateHitbox();
						icon.visible = true;
					}});
				FlxTween.tween(focusGroup, {alpha: 1}, 0.38, {ease: FlxEase.quartOut});

				var titleY:Float = focusBaseY + 22;
				var descY:Float = focusBaseY + 78;
				modName.y = titleY + 12;
				modDesc.y = descY + 12;
				FlxTween.cancelTweensOf(modName);
				FlxTween.cancelTweensOf(modDesc);
				FlxTween.tween(modName, {y: titleY}, 0.38, {ease: FlxEase.backOut, startDelay: 0.025});
				FlxTween.tween(modDesc, {y: descY}, 0.38, {ease: FlxEase.quartOut, startDelay: 0.055});
			}
			else
			{
				promotionIcon.visible = false;
				focusGroup.alpha = 0.82;
				FlxTween.tween(focusGroup, {alpha: 1}, 0.34, {ease: FlxEase.quartOut});
			}
		}
		else
		{
			FlxTween.cancelTweensOf(focusGroup);
			FlxTween.cancelTweensOf(icon);
			FlxTween.cancelTweensOf(icon.scale);
			FlxTween.cancelTweensOf(promotionIcon);
			FlxTween.cancelTweensOf(promotionIcon.scale);
			FlxTween.cancelTweensOf(modName);
			FlxTween.cancelTweensOf(modDesc);
			promotionIcon.visible = false;
			icon.visible = true;
			icon.setPosition(layoutX + 22, focusBaseY + (focusHeight - 150) * 0.5);
			icon.scale.set(145 / icon.frameWidth, 145 / icon.frameHeight);
			icon.updateHitbox();
			focusGroup.x = layoutX;
			focusGroup.y = focusBaseY;
			focusGroup.alpha = 1;
		}
	}

	function getSelectedMod():ModItem
	{
		if (modsGroup == null || curSelectedMod < 0 || curSelectedMod >= modsGroup.members.length)
			return null;
		return modsGroup.members[curSelectedMod];
	}

	function isSelectedModEnabled():Bool
	{
		var current = getSelectedMod();
		return current != null && !modsList.disabled.contains(current.folder);
	}

	function setItemEnabledVisual(item:ModItem, enabled:Bool):Void
	{
		if (item == null)
			return;
		item.icon.color = enabled ? FlxColor.WHITE : 0xFFFF6666;
		item.text.color = enabled ? FlxColor.WHITE : FlxColor.GRAY;
	}

	function toggleSelectedMod():Void
	{
		var current = getSelectedMod();
		if (current == null)
			return;

		if (modsList.disabled.contains(current.folder))
		{
			modsList.disabled.remove(current.folder);
			if (!modsList.enabled.contains(current.folder))
				modsList.enabled.push(current.folder);
		}
		else
		{
			modsList.enabled.remove(current.folder);
			if (!modsList.disabled.contains(current.folder))
				modsList.disabled.push(current.folder);
		}

		if (current.mustRestart)
			waitingToRestart = true;

		setItemEnabledVisual(current, !modsList.disabled.contains(current.folder));
		updateModDisplayData(false);
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function toggleAllMods():Void
	{
		var enableAll:Bool = modsList.disabled.length > 0;
		for (item in modsGroup.members)
		{
			if (item == null)
				continue;

			var wasEnabled:Bool = !modsList.disabled.contains(item.folder);
			if (wasEnabled != enableAll && item.mustRestart)
				waitingToRestart = true;

			if (enableAll)
			{
				modsList.disabled.remove(item.folder);
				if (!modsList.enabled.contains(item.folder))
					modsList.enabled.push(item.folder);
			}
			else
			{
				modsList.enabled.remove(item.folder);
				if (!modsList.disabled.contains(item.folder))
					modsList.disabled.push(item.folder);
			}

			setItemEnabledVisual(item, enableAll);
		}

		updateModDisplayData(false);
		checkToggleButtons();
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function checkToggleButtons():Void
	{
		if (bulkButton == null || modsList == null)
			return;

		var hasDisabled:Bool = modsList.disabled.length > 0;
		bulkButton.setLabel("TOGGLE ALL MODS");
		bulkButton.bg.color = hasDisabled ? FlxColor.GREEN : 0xFFFF6666;

		var current = getSelectedMod();
		if (current != null)
			toggleButton.setLabel("TOGGLE THIS MOD");
	}

	function updateButtonFocus():Void
	{
		for (i in 0...buttons.length)
		{
			buttons[i].ignoreCheck = true;
			buttons[i].onFocus = (i == curSelectedButton);
		}
	}

	function clearButtonFocus():Void
	{
		for (button in buttons)
		{
			button.ignoreCheck = false;
			button.onFocus = false;
		}
	}

	function getButton():MenuButton
	{
		if (buttons.length < 1)
			return null;
		return buttons[Std.int(FlxMath.bound(curSelectedButton, 0, buttons.length - 1))];
	}

	function changeSelectedButton(add:Int):Void
	{
		curSelectedButton = Std.int(FlxMath.bound(curSelectedButton + add, 0, buttons.length - 1));
		updateButtonFocus();
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function moveModToPosition(position:Int):Void
	{
		if (modsList.all.length < 2 || filteredMods.length != modsList.all.length)
			return;

		position = Std.int(FlxMath.bound(position, 0, modsList.all.length - 1));
		if (position == curSelectedMod)
			return;

		var current = getSelectedMod();
		if (current == null)
			return;

		var destination = modsGroup.members[position];
		if (current.mustRestart || (destination != null && destination.mustRestart))
			waitingToRestart = true;

		var folder:String = current.folder;
		modsGroup.remove(current, true);
		modsList.all.remove(folder);
		modsGroup.insert(position, current);
		modsList.all.insert(position, folder);
		curSelectedMod = position;

		var query:String = searchInput == null ? "" : searchInput.text;
		applySearch(query);
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function reload():Void
	{
		saveTxt();
		FlxG.autoPause = ClientPrefs.data.autoPause;
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;

		var current = getSelectedMod();
		MusicBeatState.switchState(new ModsMenuState(current != null ? current.folder : null, waitingToRestart));
	}

	function saveTxt():Void
	{
		if (modsList == null)
			return;

		var fileStr:String = "";
		for (mod in modsList.all)
		{
			if (mod.trim().length < 1)
				continue;

			if (fileStr.length > 0)
				fileStr += "\n";

			var enabled:String = modsList.disabled.contains(mod) ? "0" : "1";
			fileStr += mod + "|" + enabled;
		}

		var path:String = StorageUtil.getStorageDirectory() + "/modsList.txt";
		try
		{
			File.saveContent(path, fileStr);
		}
		catch (x:Exception) {}

		Mods.parseList();
		Mods.loadTopMod();
	}
}

class ModItem extends FlxSpriteGroup
{
	public var selectBg:FlxSprite;
	public var icon:FlxSprite;
	public var text:FlxText;
	public var totalFrames:Int = 0;
	public var cardWidth:Int = 0;
	public var visualScale:Float = 1;
	public var iconBaseScale:Float = 1;

	public var name:String = "Unknown Mod";
	public var desc:String = "No description provided.";
	public var iconFps:Int = 10;
	public var bgColor:FlxColor = 0xFF665AFF;
	public var pack:Dynamic = null;
	public var folder:String = "unknownMod";
	public var mustRestart:Bool = false;
	public var settings:Array<Dynamic> = null;

	public function setCarouselLayout(targetX:Float, targetY:Float, targetScale:Float):Void
	{
		setPosition(targetX, targetY);
		visualScale = targetScale;
		applyCarouselLayout();
	}

	public function applyCarouselLayout():Void
	{
		var currentScale:Float = FlxMath.bound(visualScale, 0.40, 1);
		// Do not scale the FlxSpriteGroup: its child offsets are not scaled with it.
		selectBg.scale.set(currentScale, currentScale);
		selectBg.updateHitbox();
		selectBg.setPosition(x, y);

		icon.scale.set(iconBaseScale * currentScale, iconBaseScale * currentScale);
		icon.updateHitbox();
		icon.setPosition(x + (12 * currentScale), y + (10 * currentScale));

		text.scale.set(currentScale, currentScale);
		text.updateHitbox();
		text.setPosition(x + (78 * currentScale), y + (27 * currentScale));
	}

	public function new(folder:String, cardWidth:Int)
	{
		super();
		this.folder = folder;
		this.cardWidth = cardWidth;
		pack = Mods.getPack(folder);

		var settingsPath:String = Paths.mods(folder + "/data/settings.json");
		if (NativeFileSystem.exists(settingsPath))
		{
			try
			{
				settings = tjson.TJSON.parse(File.getContent(settingsPath));
			}
			catch (e:Dynamic)
			{
				var errorTitle:String = "Mod name: " + Mods.currentModDirectory;
				var errorMsg:String = "An error occurred: " + e;
				CoolUtil.showPopUp(errorMsg, errorTitle);
			}
		}

		var cardHeight:Int = 76;
		selectBg = FlxSpriteUtil.drawRoundRect(new FlxSprite(0, 0)
			.makeGraphic(cardWidth, cardHeight, FlxColor.TRANSPARENT),
			0, 0, cardWidth, cardHeight, 17, 17, FlxColor.BLACK);
		selectBg.alpha = 0.82;
		add(selectBg);

		icon = new FlxSprite(12, 10);
		icon.antialiasing = ClientPrefs.data.antialiasing;
		add(icon);

		text = new FlxText(78, 0, cardWidth - 98, "", 18);
		text.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.borderSize = 1;
		text.y += 27;
		add(text);

		var isPixel:Bool = false;
		var file:String = Paths.mods(folder + "/pack.png");
		if (!NativeFileSystem.exists(file))
		{
			file = Paths.mods(folder + "/pack-pixel.png");
			isPixel = true;
		}

		var bmp:BitmapData = NativeFileSystem.getBitmap(file);
		if (bmp != null)
		{
			icon.loadGraphic(CacheSystem.cacheBitmap(file, bmp), true, 150, 150);
			if (isPixel)
				icon.antialiasing = false;
			totalFrames = Std.int(bmp.width / 150) * Std.int(bmp.height / 150);
		}
		else
		{
			icon.loadGraphic(Paths.image("unknownMod"), true, 150, 150);
			totalFrames = 1;
		}

		icon.setGraphicSize(54, 54);
		icon.updateHitbox();
		iconBaseScale = icon.scale.x;

		this.name = folder;
		if (pack != null)
		{
			if (pack.name != null)
				this.name = pack.name;
			if (pack.description != null)
				this.desc = pack.description;
			if (pack.iconFramerate != null)
				this.iconFps = pack.iconFramerate;
			if (pack.color != null)
			{
				this.bgColor = FlxColor.fromRGB(
					pack.color[0] != null ? pack.color[0] : 170,
					pack.color[1] != null ? pack.color[1] : 0,
					pack.color[2] != null ? pack.color[2] : 255);
			}
			this.mustRestart = pack.restart == true;
		}

		text.text = this.name;
		if (totalFrames > 0)
		{
			icon.animation.add("icon", [for (i in 0...totalFrames) i], iconFps);
			icon.animation.play("icon");
		}
	}
}

class MenuButton extends FlxSpriteGroup
{
	public var bg:FlxSprite;
	public var labelText:FlxText;
	public var labelAlphabet:Alphabet;
	public var icon:FlxSprite;
	public var onClick:Void->Void = null;
	public var enabled(default, set):Bool = true;
	public var onFocus(default, set):Bool = false;
	public var ignoreCheck:Bool = false;
	public var focusChangeCallback:Bool->Void = null;

	private var skipThisFrame:Bool = false;
	private var _needACheck:Bool = false;

	public function new(x:Float, y:Float, width:Int, height:Int, ?text:String = null, onClick:Void->Void = null,
		iconFrame:Int = -1, useAlphabet:Bool = false)
	{
		super(x, y);

		bg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(width, height, FlxColor.TRANSPARENT),
			0, 0, width, height, 17, 17, FlxColor.WHITE);
		bg.color = FlxColor.BLACK;
		add(bg);

		if (text != null && useAlphabet)
		{
			labelAlphabet = new Alphabet(0, 0, text, true);
			labelAlphabet.setScale(text.length > 12 ? 0.30 : 0.36);
			add(labelAlphabet);
			centerLabel();
		}
		else if (text != null)
		{
			labelText = new FlxText(6, 0, width - 12, text, 13);
			labelText.setFormat(Paths.font("vcr.ttf"), 13, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			labelText.borderSize = 1;
			add(labelText);
			centerLabel();
		}
		else if (iconFrame >= 0)
		{
			icon = new FlxSprite();
			icon.loadGraphic(Paths.image("modsMenuButtons"), true, 54, 54);
			icon.animation.add("icon", [iconFrame]);
			icon.animation.play("icon", true);
			icon.setGraphicSize(46, 46);
			icon.updateHitbox();
			// FlxSpriteGroup.add() applies this group's x/y to the child.
			// Keep icon coordinates local here to avoid a second horizontal/vertical offset.
			icon.x = (bg.width - icon.width) * 0.5;
			icon.y = (bg.height - icon.height) * 0.5;
			add(icon);
		}

		this.onClick = onClick;
		setButtonVisibility(false);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (!enabled)
		{
			onFocus = false;
			return;
		}

		if (Controls.instance.mobileC)
		{
			if (!ignoreCheck)
				onFocus = TouchUtil.overlaps(this);

			if (onFocus && TouchUtil.justReleased)
				onFocus = false;

			if (onFocus && onClick != null && !skipThisFrame && TouchUtil.justPressed)
				onClick();

			if (_needACheck)
			{
				_needACheck = false;
				setButtonVisibility(TouchUtil.overlaps(this));
			}
		}
		else
		{
			if (!ignoreCheck && !Controls.instance.controllerMode && FlxG.mouse.justMoved && FlxG.mouse.visible)
				onFocus = FlxG.mouse.overlaps(this);

			if (onFocus && onClick != null && !skipThisFrame && FlxG.mouse.justPressed)
				onClick();

			if (_needACheck)
			{
				_needACheck = false;
				if (!Controls.instance.controllerMode)
					setButtonVisibility(FlxG.mouse.overlaps(this));
			}
		}

		skipThisFrame = false;
	}

	function set_onFocus(newValue:Bool):Bool
	{
		var lastFocus:Bool = onFocus;
		onFocus = newValue;
		if (onFocus != lastFocus && enabled)
			setButtonVisibility(onFocus);
		return newValue;
	}

	function set_enabled(newValue:Bool):Bool
	{
		enabled = newValue;
		skipThisFrame = true;
		setButtonVisibility(false);
		alpha = enabled ? 1 : 0.4;
		_needACheck = enabled;
		return newValue;
	}

	public function setLabel(value:String):Void
	{
		if (labelAlphabet != null)
		{
			labelAlphabet.text = value;
			labelAlphabet.setScale(value.length > 12 ? 0.30 : 0.36);
			centerLabel();
		}
		else if (labelText != null)
		{
			labelText.text = value;
			labelText.size = value.length > 14 ? 12 : 14;
			labelText.setFormat(Paths.font("vcr.ttf"), Std.int(labelText.size), FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			labelText.borderSize = 1;
			centerLabel();
		}
	}

	public function setButtonVisibility(focusVal:Bool):Void
	{
		alpha = enabled ? 1 : 0.4;
		bg.color = focusVal ? FlxColor.WHITE : FlxColor.BLACK;
		bg.alpha = focusVal ? 0.88 : 0.68;

		if (labelAlphabet != null)
		{
			labelAlphabet.alpha = enabled ? 1 : 0.55;
			for (letter in labelAlphabet.letters)
				letter.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
		}
		else if (labelText != null)
		{
			labelText.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
			labelText.alpha = enabled ? 1 : 0.55;
		}
		if (icon != null)
		{
			icon.alpha = enabled ? (focusVal ? 1 : 0.72) : 0.4;
			icon.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
		}
		if (!enabled)
			alpha = 0.4;
		if (focusChangeCallback != null)
			focusChangeCallback(focusVal);
	}

	public function centerLabel():Void
	{
		if (labelAlphabet != null)
		{
			var alphabetWidth:Float = labelAlphabet.letters.length > 0
				? labelAlphabet.letters[0].rowWidth * labelAlphabet.scale.x : 0;
			var alphabetMaxWidth:Float = Math.max(1, bg.width - 24);
			if (alphabetWidth > alphabetMaxWidth)
			{
				var fitScale:Float = labelAlphabet.scale.x * (alphabetMaxWidth / alphabetWidth);
				labelAlphabet.setScale(fitScale);
				alphabetWidth = labelAlphabet.letters.length > 0
					? labelAlphabet.letters[0].rowWidth * labelAlphabet.scale.x : 0;
			}
			var alphabetHeight:Float = labelAlphabet.letters.length > 0
				? labelAlphabet.letters[0].height : 0;
			labelAlphabet.x = bg.x + (bg.width - alphabetWidth) * 0.5;
			labelAlphabet.y = bg.y + (bg.height - alphabetHeight) * 0.5;
			return;
		}
		if (labelText == null)
			return;
		// Re-center against the already-positioned background after every label change.
		labelText.x = bg.x + 6;
		labelText.y = bg.y + (bg.height - labelText.height) * 0.5;
	}
}
