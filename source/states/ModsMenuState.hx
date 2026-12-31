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
	var modCountsText:FlxText;
	var noModsTxt:FlxText;
	var noResultsTxt:FlxText;

	var focusGroup:FlxSpriteGroup;
	var focusPanel:FlxSprite;
	var icon:FlxSprite;
	var displayedIconGraphic:FlxGraphic = null;
	var displayedIconFrameCount:Int = -1;
	var displayedIconFps:Int = -1;
	var promotionIcon:FlxSprite;
	var modName:Alphabet;
	var modDesc:FlxText;
	var modStatusBg:FlxSprite;
	var modStatusText:FlxText;
	var modRestartText:FlxText;

	var actionsBg:FlxSprite;
	var moveToTopButton:MenuButton;
	var moveUpButton:MenuButton;
	var moveDownButton:MenuButton;
	var settingsButton:MenuButton;
	var toggleButton:MenuButton;
	var bulkButton:MenuButton;
	var reloadButton:MenuButton;
	var buttons:Array<MenuButton> = [];

	var filteredMods:Array<Int> = [];
	var laidOutItems:Array<ModItem> = [];
	var layoutItemsScratch:Array<ModItem> = [];
	var carouselAnimatedItems:Array<ModItem> = [];
	var carouselAnimationTime:Float = 0;
	var carouselAnimationDuration:Float = 0;
	var skipMemoryCompaction:Bool = false;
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

	public function new(startMod:String = null, restartPending:Bool = false, skipMemoryCompaction:Bool = false)
	{
		this.startMod = startMod;
		this.waitingToRestart = restartPending;
		this.skipMemoryCompaction = skipMemoryCompaction;
		super();
	}

	override function create()
	{
		var daButton:String = controls.mobileC ? "B" : "BACKSPACE";
		var cutoutWidth:Float = MobileScaleMode.gameCutoutSize.x / 1.5;

		CacheSystem.clearStoredMemory();
		CacheSystem.clearUnusedMemory(!skipMemoryCompaction);
		skipMemoryCompaction = false;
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
		actionsY = FlxG.height - 206;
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
		searchIcon.antialiasing = ClientPrefs.data.antialiasing;
		add(searchIcon);

		searchInput = new PsychUIInputText(layoutX + 48, searchY + 9, panelWidth - 66, "", 18);
		searchInput.maxLength = 64;
		searchInput.bg.alpha = 0;
		searchInput.behindText.alpha = 0;
		searchInput.textObj.color = FlxColor.WHITE;
		searchInput.textObj.font = Paths.font("vcr.ttf");
		searchInput.textObj.size = 18;
		searchInput.textObj.antialiasing = ClientPrefs.data.antialiasing;
		searchInput.caret.color = FlxColor.WHITE;
		searchInput.onChange = function(oldText:String, newText:String)
		{
			applySearch(newText);
		};
		add(searchInput);

		searchPrompt = new FlxText(layoutX + 50, searchY + 14, panelWidth - 80, "SEARCH MODS...", 16);
		searchPrompt.setFormat(Paths.font("vcr.ttf"), 16, 0xFFAAAAAA, LEFT);
		searchPrompt.antialiasing = ClientPrefs.data.antialiasing;
		searchPrompt.scrollFactor.set();
		add(searchPrompt);

		// Keep the stats line in the narrow gap below the search field.
		// It spans the centered panel width, stays outside the search background,
		// and is layered above the carousel without overlapping the focus panel.
		modCountsText = new FlxText(layoutX, searchY + searchHeight + 4, panelWidth, "", 12);
		modCountsText.setFormat(Paths.font("vcr.ttf"), 12, FlxColor.WHITE, CENTER,
			FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		modCountsText.borderSize = 1;
		modCountsText.antialiasing = ClientPrefs.data.antialiasing;
		modCountsText.scrollFactor.set();
		add(modCountsText);

		focusGroup = new FlxSpriteGroup(layoutX, focusBaseY);
		focusPanel = FlxSpriteUtil.drawRoundRect(new FlxSprite(0, 0)
			.makeGraphic(panelWidth, focusHeight, FlxColor.TRANSPARENT),
			0, 0, panelWidth, focusHeight, 22, 22, FlxColor.BLACK);
		focusPanel.alpha = 0.82;
		focusGroup.add(focusPanel);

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
		modStatusText.antialiasing = ClientPrefs.data.antialiasing;
		focusGroup.add(modStatusText);

		modDesc = new FlxText(188, 78, panelWidth - 216, "", 18);
		modDesc.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT);
		modDesc.antialiasing = ClientPrefs.data.antialiasing;
		modDesc.wordWrap = true;
		focusGroup.add(modDesc);

		modRestartText = new FlxText(188, focusHeight - 28, panelWidth - 210, "", 12);
		modRestartText.setFormat(Paths.font("vcr.ttf"), 12, 0xFFCCCCCC, RIGHT);
		modRestartText.antialiasing = ClientPrefs.data.antialiasing;
		focusGroup.add(modRestartText);
		add(focusGroup);

		// The cover is a state-level sprite, not a focusGroup child. Its position
		// is always calculated from focusPanel's actual world-space bounds.
		icon = new FlxSprite();
		icon.antialiasing = ClientPrefs.data.antialiasing;
		icon.visible = false;
		add(icon);

		noModsTxt = new FlxText(layoutX + 20, focusBaseY + 70, panelWidth - 40,
			Language.getPhrase("no_mods_installed", "NO MODS INSTALLED\nPRESS {1} TO EXIT OR INSTALL A MOD", [daButton]), 30);
		noModsTxt.setFormat(Paths.font("vcr.ttf"), 30, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		noModsTxt.borderSize = 2;
		noModsTxt.antialiasing = ClientPrefs.data.antialiasing;
		noModsTxt.visible = false;
		add(noModsTxt);

		noResultsTxt = new FlxText(layoutX + 20, focusBaseY + 70, panelWidth - 40,
			"NO MODS MATCH YOUR SEARCH", 28);
		noResultsTxt.setFormat(Paths.font("vcr.ttf"), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		noResultsTxt.borderSize = 2;
		noResultsTxt.antialiasing = ClientPrefs.data.antialiasing;
		noResultsTxt.visible = false;
		add(noResultsTxt);

		actionsBg = FlxSpriteUtil.drawRoundRect(new FlxSprite(actionsX, actionsY)
			.makeGraphic(actionsWidth, 180, FlxColor.TRANSPARENT),
			0, 0, actionsWidth, 180, 19, 19, FlxColor.BLACK);
		actionsBg.alpha = 0.78;
		add(actionsBg);

		var actionTitle = new Alphabet(actionsX + 16, actionsY + 7, "MOD ACTIONS", true);
		actionTitle.setScale(0.20);
		actionTitle.alpha = 0.72;
		add(actionTitle);

		var innerPad:Int = 16;
		var buttonGap:Int = 10;
		var buttonWidth:Int = Std.int((actionsWidth - (innerPad * 2) - (buttonGap * 3)) / 4);
		var buttonHeight:Int = 60;
		var firstRowY:Float = actionsY + 30;
		var secondRowY:Float = actionsY + 100;
		var firstRowX:Float = actionsX + innerPad;
		var secondRowWidth:Float = (buttonWidth * 3) + (buttonGap * 2);
		var secondRowX:Float = actionsX + ((actionsWidth - secondRowWidth) * 0.5);

		moveToTopButton = new MenuButton(firstRowX, firstRowY, buttonWidth, buttonHeight, null,
			function() moveModToPosition(0), 0);
		add(moveToTopButton);
		buttons.push(moveToTopButton);

		moveUpButton = new MenuButton(firstRowX + (buttonWidth + buttonGap), firstRowY, buttonWidth, buttonHeight, null,
			function() moveModToPosition(curSelectedMod - 1), 1);
		add(moveUpButton);
		buttons.push(moveUpButton);

		moveDownButton = new MenuButton(firstRowX + ((buttonWidth + buttonGap) * 2), firstRowY, buttonWidth, buttonHeight, null,
			function() moveModToPosition(curSelectedMod + 1), 2);
		add(moveDownButton);
		buttons.push(moveDownButton);

		settingsButton = new MenuButton(firstRowX + ((buttonWidth + buttonGap) * 3), firstRowY, buttonWidth, buttonHeight, null, function()
		{
			var current = getSelectedMod();
			if (current != null && current.settings != null && current.settings.length > 0)
				openSubState(new ModSettingsSubState(current.settings, current.folder, current.name));
		}, 3);
		add(settingsButton);
		buttons.push(settingsButton);

		toggleButton = new MenuButton(secondRowX, secondRowY, buttonWidth, buttonHeight, null, toggleSelectedMod, 4);
		toggleButton.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				toggleButton.bg.color = isSelectedModEnabled() ? 0xFF2EAD55 : 0xFFE53935;
		};
		add(toggleButton);
		buttons.push(toggleButton);

		bulkButton = new MenuButton(secondRowX + (buttonWidth + buttonGap), secondRowY, buttonWidth, buttonHeight, "TOGGLE ALL MODS", toggleAllMods, -1, true);
		bulkButton.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				bulkButton.bg.color = modsList.disabled.length > 0 ? 0xFF2EAD55 : 0xFFE53935;
		};
		add(bulkButton);
		buttons.push(bulkButton);

		reloadButton = new MenuButton(secondRowX + ((buttonWidth + buttonGap) * 2), secondRowY, buttonWidth, buttonHeight, "RELOAD", reload, -1, true);
		add(reloadButton);
		buttons.push(reloadButton);

		var bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
		bottomBG.alpha = 0.55;
		add(bottomBG);

		var bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width,
			Language.getPhrase("mods_leave", "Press {1} To Leave", [daButton]), 16);
		bottomText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER);
		bottomText.antialiasing = ClientPrefs.data.antialiasing;
		bottomText.scrollFactor.set();
		add(bottomText);

		_lastControllerMode = controls.controllerMode;
		applySearch("");
		checkToggleButtons();
		updateModCounts();

		if (modsList.all.length < 1)
		{
			focusGroup.visible = false;
			noModsTxt.visible = true;
			moveToTopButton.enabled = false;
			moveUpButton.enabled = false;
			moveDownButton.enabled = false;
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
				// Only the four cards directly below the selected mod can be visible here.
				var firstVisiblePosition:Int = selectedFilterIndex + 1;
				var lastVisiblePosition:Int = Std.int(Math.min(filteredMods.length - 1, selectedFilterIndex + 4));
				for (position in firstVisiblePosition...lastVisiblePosition + 1)
				{
					var modIndex:Int = filteredMods[position];
					if (modIndex < 0 || modIndex >= modsGroup.members.length)
						continue;
					var item = modsGroup.members[modIndex];
					if (item != null && item.visible && FlxG.mouse.overlaps(item))
					{
						swipeCandidatePosition = position;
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
				|| item.searchName.indexOf(normalized) >= 0
				|| item.searchFolder.indexOf(normalized) >= 0
				|| item.searchDesc.indexOf(normalized) >= 0)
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
		checkReorderButtons();
		lastSearchText = normalized;
		updateItemPositions(false);
		updateModDisplayData(false);
	}

	function checkReorderButtons():Void
	{
		if (moveToTopButton == null || moveUpButton == null || moveDownButton == null)
			return;

		var canReorder:Bool = modsList != null && modsList.all.length > 1
			&& filteredMods.length == modsList.all.length;
		moveToTopButton.enabled = canReorder;
		moveUpButton.enabled = canReorder;
		moveDownButton.enabled = canReorder;
	}

	function selectFilteredPosition(position:Int, animate:Bool = false):Void
	{
		if (filteredMods.length < 1)
			return;
		position = Std.int(FlxMath.bound(position, 0, filteredMods.length - 1));
		if (position == selectedFilterIndex && curSelectedMod == filteredMods[position])
			return;

		selectedFilterIndex = position;
		curSelectedMod = filteredMods[selectedFilterIndex];
		updateItemPositions(true);
		updateModDisplayData(animate);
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

		// Cancel the previous carousel animation once, rather than cancelling
		// one independent tween for every card.
		FlxTween.cancelTweensOf(this);
		for (animatedItem in carouselAnimatedItems)
		{
			if (animatedItem != null)
				animatedItem.layoutTweening = false;
		}
		carouselAnimatedItems.resize(0);
		carouselAnimationTime = 0;

		// Only the card just above the focus area and the four visible cards
		// below it can affect the carousel. Keep the previous window as well
		// so cards leaving it can be hidden and have their tweens cancelled.
		var firstPosition:Int = 0;
		var lastPosition:Int = -1;
		if (filteredMods.length > 0)
		{
			firstPosition = Std.int(Math.max(0, Math.ceil(selectedFilterIndex + dragOffset - 1.02)));
			lastPosition = Std.int(Math.min(filteredMods.length - 1, Math.floor(selectedFilterIndex + dragOffset + 4.98)));
		}

		var previousItems:Array<ModItem> = laidOutItems;
		var nextItems:Array<ModItem> = layoutItemsScratch;
		nextItems.resize(0);

		if (lastPosition >= firstPosition)
		{
			for (position in firstPosition...lastPosition + 1)
			{
				var modIndex:Int = filteredMods[position];
				if (modIndex < 0 || modIndex >= modsGroup.members.length)
					continue;

				var item = modsGroup.members[modIndex];
				if (item != null)
					nextItems.push(item);
			}
		}

		// Cards that left the local window no longer need updates or hit testing.
		for (item in previousItems)
		{
			if (item != null && !nextItems.contains(item))
			{
				item.visible = false;
				item.active = false;
				item.cancelCarouselLayoutTween();
				if (item.alpha != 0)
					item.alpha = 0;
			}
		}

		var cardWidth:Float = panelWidth - 16;
		var maxCarouselDelay:Float = 0;
		if (lastPosition >= firstPosition)
		{
			for (position in firstPosition...lastPosition + 1)
			{
				var modIndex:Int = filteredMods[position];
				if (modIndex < 0 || modIndex >= modsGroup.members.length)
					continue;

				var item = modsGroup.members[modIndex];
				if (item == null)
					continue;

				var relativePosition:Float = position - selectedFilterIndex - dragOffset;
				// Keep the card immediately approaching/leaving the focus panel in
				// the layout calculation as the source of the focus-card animation.
				var wasVisible:Bool = item.visible;
				var shouldShow:Bool = relativePosition > 0.02 && relativePosition <= 4.98;
				var shouldLayout:Bool = relativePosition >= -1.02 && relativePosition <= 4.98;
				item.visible = shouldShow;
				item.active = shouldShow;

				if (!shouldLayout)
				{
					item.cancelCarouselLayoutTween();
					if (item.alpha != 0)
						item.alpha = 0;
					continue;
				}

				var depth:Float = relativePosition - 1;
				// Reduce the thumbnails more decisively deeper in the stack.
				var targetScale:Float = Math.max(0.42, 0.76 - (depth * 0.09));
				// Center the actual scaled card around the panel center, not its left edge.
				var targetX:Float = layoutX + 8 + ((cardWidth * (1 - targetScale)) * 0.5);
				var targetY:Float = carouselStartY + (depth * 60);
				if (item.selectBg.color != item.bgColor)
					item.selectBg.color = item.bgColor;
				if (item.selectBg.alpha != 0.82)
					item.selectBg.alpha = 0.82;

				if (!shouldShow)
				{
					item.cancelCarouselLayoutTween();
					if (item.alpha != 0)
						item.alpha = 0;
					item.setCarouselLayout(targetX, targetY, targetScale);
					continue;
				}

				if (animate)
				{
					if (!wasVisible)
					{
						item.setCarouselLayout(targetX + 10, targetY + 46, targetScale * 0.78);
						item.alpha = 0.2;
					}
					else
						item.applyCarouselLayout();

					var cardDelay:Float = Math.max(0, depth) * 0.035;
					item.carouselStartX = item.x;
					item.carouselStartY = item.y;
					item.carouselStartScale = item.visualScale;
					item.carouselStartAlpha = item.alpha;
					item.carouselTargetX = targetX;
					item.carouselTargetY = targetY;
					item.carouselTargetScale = targetScale;
					item.carouselTargetAlpha = 1;
					item.carouselDelay = cardDelay;
					item.layoutTweening = true;
					carouselAnimatedItems.push(item);
					if (cardDelay > maxCarouselDelay)
						maxCarouselDelay = cardDelay;
				}
				else
				{
					item.cancelCarouselLayoutTween();
					if (item.alpha != 1)
						item.alpha = 1;
					item.setCarouselLayout(targetX, targetY, targetScale);
				}
			}
		}

		// Reuse the two small arrays so touch-drag updates do not allocate
		// a fresh collection every frame.
		laidOutItems = nextItems;
		layoutItemsScratch = previousItems;
		layoutItemsScratch.resize(0);

		if (carouselAnimatedItems.length > 0)
		{
			carouselAnimationDuration = 0.62 + maxCarouselDelay;
			FlxTween.tween(this, {carouselAnimationTime: carouselAnimationDuration}, carouselAnimationDuration,
				{ease: FlxEase.linear,
				 onUpdate: function(tween:FlxTween) updateCarouselAnimation(),
				 onComplete: function(tween:FlxTween) updateCarouselAnimation(true)});
		}
	}

	function updateCarouselAnimation(forceComplete:Bool = false):Void
	{
		if (carouselAnimatedItems.length < 1)
			return;

		var elapsedTime:Float = forceComplete ? carouselAnimationDuration : carouselAnimationTime;
		for (item in carouselAnimatedItems)
		{
			if (item == null || !item.layoutTweening)
				continue;

			var progress:Float = FlxMath.bound((elapsedTime - item.carouselDelay) / 0.62, 0, 1);
			if (progress <= 0)
				continue;

			var easedProgress:Float = FlxEase.backOut(progress);
			item.x = FlxMath.lerp(item.carouselStartX, item.carouselTargetX, easedProgress);
			item.y = FlxMath.lerp(item.carouselStartY, item.carouselTargetY, easedProgress);
			item.visualScale = FlxMath.lerp(item.carouselStartScale, item.carouselTargetScale, easedProgress);
			item.alpha = FlxMath.lerp(item.carouselStartAlpha, item.carouselTargetAlpha, easedProgress);
			// Keep child hitboxes synchronized during the animation: mouse overlap
			// checks use the live card bounds while the carousel is moving.
			item.applyCarouselLayout();

			if (progress >= 1)
				item.layoutTweening = false;
		}

		if (forceComplete)
			carouselAnimatedItems.resize(0);
	}

	function updateModDisplayData(animate:Bool = false):Void
	{
		var current = getSelectedMod();
		if (current == null)
		{
			FlxTween.cancelTweensOf(focusGroup);
			FlxTween.cancelTweensOf(icon);
			FlxTween.cancelTweensOf(icon.scale);
			icon.visible = false;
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

		if (bg.color != current.bgColor)
		{
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 0.45, bg.color, current.bgColor);
		}

		FlxTween.cancelTweensOf(icon);
		FlxTween.cancelTweensOf(icon.scale);
		icon.visible = true;
		icon.alpha = 1;

		// Reuse the existing sheet/animation when consecutive mods share the
		// same graphic and frame layout (commonly the fallback "unknownMod").
		var iconGraphicChanged:Bool = displayedIconGraphic != current.icon.graphic;
		if (iconGraphicChanged)
		{
			// Rebuild the display sprite from the source graphic with the same
			// frame dimensions used by the mod pack, preserving reliable animation setup.
			icon.loadGraphic(current.icon.graphic, true, 150, 150);
			displayedIconGraphic = current.icon.graphic;
			displayedIconFrameCount = -1;
			displayedIconFps = -1;
		}
		icon.antialiasing = current.icon.antialiasing;

		if (current.totalFrames > 0)
		{
			if (iconGraphicChanged || displayedIconFrameCount != current.totalFrames || displayedIconFps != current.iconFps)
			{
				icon.animation.add("icon", current.animationFrames, current.iconFps);
				displayedIconFrameCount = current.totalFrames;
				displayedIconFps = current.iconFps;
			}
			var sourceFrame:Int = current.icon.animation.frameIndex;
			var sourceAnimationFrame:Int = current.icon.animation.curAnim != null
				? current.icon.animation.curAnim.curFrame : sourceFrame;
			var displayedAnimation = icon.animation.curAnim;
			var needsAnimationSync:Bool = iconGraphicChanged || displayedAnimation == null
				|| displayedAnimation.curFrame != sourceAnimationFrame || icon.animation.frameIndex != sourceFrame;
			if (needsAnimationSync)
			{
				icon.animation.play("icon", true, false, sourceAnimationFrame);
				// curFrame only changes the animation's internal index. frameIndex
				// applies the matching FlxFrame to the sprite immediately.
				icon.animation.frameIndex = sourceFrame;
			}
		}

		var visibleTitle:String = current.displayName;
		if (modName.text != visibleTitle)
			modName.text = visibleTitle;
		var titleScale:Float = visibleTitle.length > 28 ? 0.29 : (visibleTitle.length > 20 ? 0.34 : 0.40);
		if (Math.abs(modName.scale.x - titleScale) > 0.0001 || Math.abs(modName.scale.y - titleScale) > 0.0001)
			modName.setScale(titleScale);
		var titleWidth:Float = modName.letters.length > 0 ? modName.letters[0].rowWidth * modName.scale.x : 0;
		modName.x = layoutX + 188 + ((panelWidth - 360 - titleWidth) * 0.5);
		modName.y = focusBaseY + 22;

		var description:String = current.displayDesc;
		if (modDesc.text != description)
			modDesc.text = description;
		modRestartText.visible = current.mustRestart;
		var restartMessage:String = current.mustRestart ? "RESTART REQUIRED AFTER CHANGING THIS MOD" : "";
		if (modRestartText.text != restartMessage)
			modRestartText.text = restartMessage;

		settingsButton.enabled = current.settings != null && current.settings.length > 0;
		toggleButton.enabled = true;
		bulkButton.enabled = modsList.all.length > 0;
		reloadButton.enabled = true;
		updateSelectedModStatus(current);

		var targetIconScaleX:Float = 145 / icon.frameWidth;
		var targetIconScaleY:Float = 145 / icon.frameHeight;
		// Derive the image slot from the panel itself, not from carousel or group coordinates.
		var targetIconX:Float = focusPanel.x + 34;
		var targetIconY:Float = focusPanel.y + (focusPanel.height - 145) * 0.5;

		FlxTween.cancelTweensOf(focusGroup);
		FlxTween.cancelTweensOf(modName);
		FlxTween.cancelTweensOf(modDesc);

		focusGroup.x = layoutX;
		focusGroup.y = focusBaseY;
		icon.setPosition(targetIconX, targetIconY);
		icon.scale.set(targetIconScaleX, targetIconScaleY);
		icon.updateHitbox();
		icon.visible = true;

		if (animate)
		{
			// One sprite, one fixed target, and a short settle entirely inside the panel.
			// No thumbnail origin, parent movement, clipping guess, or hand-off between sprites.
			icon.setPosition(targetIconX, targetIconY + 9);
			icon.scale.set(targetIconScaleX * 0.90, targetIconScaleY * 0.90);
			icon.alpha = 0.35;
			FlxTween.tween(icon, {x: targetIconX, y: targetIconY, alpha: 1}, 0.38, {ease: FlxEase.quartOut});
			FlxTween.tween(icon.scale, {x: targetIconScaleX, y: targetIconScaleY}, 0.38,
				{ease: FlxEase.quartOut, onComplete: function(tween:FlxTween)
				{
					icon.setPosition(targetIconX, targetIconY);
					icon.scale.set(targetIconScaleX, targetIconScaleY);
					icon.alpha = 1;
					icon.updateHitbox();
				}});

			var titleY:Float = focusBaseY + 22;
			var descY:Float = focusBaseY + 78;
			modName.y = titleY + 12;
			modDesc.y = descY + 12;
			FlxTween.tween(modName, {y: titleY}, 0.38, {ease: FlxEase.quartOut, startDelay: 0.025});
			FlxTween.tween(modDesc, {y: descY}, 0.38, {ease: FlxEase.quartOut, startDelay: 0.055});
			focusGroup.alpha = 0.92;
			FlxTween.tween(focusGroup, {alpha: 1}, 0.30, {ease: FlxEase.quartOut});
		}
		else
		{
			icon.alpha = 1;
			icon.setPosition(targetIconX, targetIconY);
			icon.scale.set(targetIconScaleX, targetIconScaleY);
			focusGroup.alpha = 1;
		}
	}

	function getSelectedMod():ModItem
	{
		if (modsGroup == null || curSelectedMod < 0 || curSelectedMod >= modsGroup.members.length)
			return null;
		return modsGroup.members[curSelectedMod];
	}

	function updateSelectedModStatus(current:ModItem):Void
	{
		if (current != null)
		{
			var enabled:Bool = !modsList.disabled.contains(current.folder);
			var statusText:String = enabled ? "ENABLED" : "DISABLED";
			var statusColor:FlxColor = enabled ? 0xFF2EAD55 : 0xFFE53935;
			var largeIconColor:FlxColor = enabled ? FlxColor.WHITE : 0xFFFF7777;
			var titleColor:FlxColor = enabled ? FlxColor.WHITE : 0xFFCCCCCC;

			setItemEnabledVisual(current, enabled);
			if (modStatusText.text != statusText)
				modStatusText.text = statusText;
			if (modStatusBg.color != statusColor)
				modStatusBg.color = statusColor;
			if (icon.color != largeIconColor)
				icon.color = largeIconColor;
			for (letter in modName.letters)
			{
				if (letter.color != titleColor)
					letter.color = titleColor;
			}
			if (toggleButton.bg.color != statusColor)
				toggleButton.bg.color = statusColor;
		}

		checkToggleButtons();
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
		var iconColor:FlxColor = enabled ? FlxColor.WHITE : 0xFFFF6666;
		var textColor:FlxColor = enabled ? FlxColor.WHITE : FlxColor.GRAY;
		if (item.icon.color != iconColor)
			item.icon.color = iconColor;
		if (item.text.color != textColor)
			item.text.color = textColor;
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

		updateSelectedModStatus(current);
		updateModCounts();
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function toggleAllMods():Void
	{
		var enableAll:Bool = modsList.disabled.length > 0;
		var disabledLookup = new haxe.ds.StringMap<Bool>();
		var processedFolders = new haxe.ds.StringMap<Bool>();
		var nextEnabled:Array<String> = [];
		var nextDisabled:Array<String> = [];

		for (folder in modsList.disabled)
			disabledLookup.set(folder, true);

		for (item in modsGroup.members)
		{
			if (item == null)
				continue;

			// Preserve the previous first-occurrence behavior if a malformed list has duplicates.
			if (!processedFolders.exists(item.folder))
			{
				processedFolders.set(item.folder, true);
				var wasEnabled:Bool = !disabledLookup.exists(item.folder);
				if (wasEnabled != enableAll && item.mustRestart)
					waitingToRestart = true;

				if (enableAll)
					nextEnabled.push(item.folder);
				else
					nextDisabled.push(item.folder);
			}

			setItemEnabledVisual(item, enableAll);
		}

		modsList.enabled = nextEnabled;
		modsList.disabled = nextDisabled;
		updateModCounts();
		updateSelectedModStatus(getSelectedMod());
		FlxG.sound.play(Paths.sound("scrollMenu"), 0.6);
	}

	function updateModCounts():Void
	{
		if (modCountsText == null || modsList == null)
			return;

		var totalMods:Int = modsList.all.length;
		var statusLine:String;
		if (totalMods <= 0)
			statusLine = "NO MODS INSTALLED";
		else
		{
			// Mods.parseList() keeps these lists in sync, so reading their lengths
			// is constant-time and avoids rescanning every mod during UI updates.
			var activeMods:Int = modsList.enabled.length;
			var disabledMods:Int = modsList.disabled.length;
			var activeLabel:String = activeMods > 0 ? "ACTIVE MODS: " + activeMods : "NO ACTIVE MODS";
			var disabledLabel:String = disabledMods > 0 ? "MODS DISABLED: " + disabledMods : "NO DISABLED MODS";
			statusLine = "TOTAL MODS: " + totalMods + " // " + activeLabel + " // " + disabledLabel;
		}

		// Avoid regenerating the FlxText bitmap when the displayed values did not change.
		if (modCountsText.text != statusLine)
			modCountsText.text = statusLine;
	}

	function checkToggleButtons():Void
	{
		if (bulkButton == null || modsList == null)
			return;

		var hasDisabled:Bool = modsList.disabled.length > 0;
		bulkButton.setLabel("TOGGLE ALL MODS");
		var bulkColor:FlxColor = hasDisabled ? 0xFF2EAD55 : 0xFFE53935;
		if (bulkButton.bg.color != bulkColor)
			bulkButton.bg.color = bulkColor;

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
		MusicBeatState.switchState(new ModsMenuState(current != null ? current.folder : null, waitingToRestart, true));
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
	public var animationFrames:Array<Int> = [];
	public var cardWidth:Int = 0;
	public var visualScale:Float = 1;
	public var iconBaseScale:Float = 1;
	public var layoutTweening:Bool = false;
	public var carouselStartX:Float = 0;
	public var carouselStartY:Float = 0;
	public var carouselStartScale:Float = 1;
	public var carouselStartAlpha:Float = 1;
	public var carouselTargetX:Float = 0;
	public var carouselTargetY:Float = 0;
	public var carouselTargetScale:Float = 1;
	public var carouselTargetAlpha:Float = 1;
	public var carouselDelay:Float = 0;

	public var name:String = "Unknown Mod";
	public var desc:String = "No description provided.";
	public var displayName:String = "";
	public var displayDesc:String = "";
	public var searchName:String = "";
	public var searchFolder:String = "";
	public var searchDesc:String = "";
	public var iconFps:Int = 10;
	public var bgColor:FlxColor = 0xFF665AFF;
	public var pack:Dynamic = null;
	public var folder:String = "unknownMod";
	public var mustRestart:Bool = false;
	public var settings:Array<Dynamic> = null;

	public function cancelCarouselLayoutTween():Void
	{
		layoutTweening = false;
	}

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
		// Items outside the first carousel window must begin hidden; the optimized
		// layout intentionally touches only the current and previous visible window.
		visible = false;
		active = false;
		alpha = 0;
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
		text.antialiasing = ClientPrefs.data.antialiasing;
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

		searchName = this.name.toLowerCase();
		searchFolder = this.folder.toLowerCase();
		searchDesc = this.desc == null ? "" : this.desc.toLowerCase();

		displayName = this.name == null ? "" : this.name;
		if (haxe.Utf8.length(displayName) > 50)
			displayName = haxe.Utf8.sub(displayName, 0, 47) + "...";
		displayDesc = this.desc == null ? "" : this.desc;
		if (haxe.Utf8.length(displayDesc) > 125)
			displayDesc = haxe.Utf8.sub(displayDesc, 0, 122) + "...";

		text.text = this.name;
		if (totalFrames > 0)
		{
			animationFrames = [for (i in 0...totalFrames) i];
			icon.animation.add("icon", animationFrames, iconFps);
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
			labelText.antialiasing = ClientPrefs.data.antialiasing;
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
		if (enabled == newValue)
			return newValue;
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
			if (labelAlphabet.text == value)
				return;
			labelAlphabet.text = value;
			labelAlphabet.setScale(value.length > 12 ? 0.30 : 0.36);
			centerLabel();
		}
		else if (labelText != null)
		{
			if (labelText.text == value)
				return;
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
		var targetBgColor:FlxColor = focusVal ? FlxColor.WHITE : FlxColor.BLACK;
		var targetBgAlpha:Float = focusVal ? 0.88 : 0.68;
		if (bg.color != targetBgColor)
			bg.color = targetBgColor;
		if (bg.alpha != targetBgAlpha)
			bg.alpha = targetBgAlpha;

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
