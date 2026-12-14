package states;

import openfl.display.BitmapData;
import backend.Mods;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSpriteUtil;
import options.ModSettingsSubState;
import mikolka.vslice.ui.title.TitleState;
import mikolka.funkin.custom.mobile.MobileScaleMode;

class ModsMenuState extends MusicBeatState
{
	var bg:FlxSprite;
	var icon:FlxSprite;
	var modName:Alphabet;
	var modDesc:FlxText;
	var modRestartText:FlxText;
	var modsList:ModsList = null;

	var bgList:FlxSprite;
	var buttonReload:MenuButton;
	//var buttonModFolder:MenuButton;
	var buttonEnableAll:MenuButton;
	var buttonDisableAll:MenuButton;
	var buttons:Array<MenuButton> = [];
	var settingsButton:MenuButton;

	var bgTitle:FlxSprite;
	var bgDescription:FlxSprite;
	var bgButtons:FlxSprite;
	var modsHeader:FlxText;
	var modMetaText:FlxText;
	var modStatusText:FlxText;

	public static var modsGroup:FlxTypedGroup<ModItem>;
	public static var curSelectedMod:Int = 0;

	var hoveringOnMods:Bool = true;
	var curSelectedButton:Int = 0; ///-1 = Enable/Disable All, -2 = Reload
	var modNameInitialY:Float = 0;

	var noModsSine:Float = 0;
	var noModsTxt:FlxText;

	var _lastControllerMode:Bool = false;
	var startMod:String = null;

	public function new(startMod:String = null)
	{
		this.startMod = startMod;
		super();
	}

	override function create()
	{
		var daButton:String = "BACKSPACE";
		var cutout:Float = MobileScaleMode.gameCutoutSize.x / 1.5;

		if (controls.mobileC)
			daButton = 'B';
		CacheSystem.clearStoredMemory();
		CacheSystem.clearUnusedMemory();
		persistentUpdate = false;

		modsList = Mods.parseList();
		Mods.loadTopMod();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("In the Menus", null);
		#end

		// Keep the original dynamic background and the selected mod's tint.
		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF665AFF;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.setGraphicSize(Std.int(bg.width * 1.175));
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		// Responsive two-column layout. The right column always uses the actual
		// remaining width, avoiding panels extending beyond the game viewport.
		var panelTop:Float = 38;
		var footerHeight:Float = 26;
		var sideX:Float = cutout + 26;
		var sideWidth:Int = 350;
		var columnGap:Float = 16;
		var detailX:Float = sideX + sideWidth + columnGap;
		var detailWidth:Int = Std.int(Math.max(1, FlxG.width - detailX - 24));
		var sideHeight:Int = Std.int(Math.max(320, Math.min(470, FlxG.height - panelTop - 156)));
		var sideBottom:Float = panelTop + sideHeight;

		// Create every panel before its contents so no background can cover text,
		// cards, or buttons later in the display list.
		bgList = FlxSpriteUtil.drawRoundRect(new FlxSprite(sideX, panelTop).makeGraphic(sideWidth, sideHeight, FlxColor.TRANSPARENT),
			0, 0, sideWidth, sideHeight, 20, 20, 0xFF151B29);
		bgList.alpha = 0.88;
		add(bgList);

		modsHeader = new FlxText(bgList.x + 16, bgList.y + 12, bgList.width - 32, '', 18);
		modsHeader.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT);
		modsHeader.text = 'MOD LIBRARY  /  ' + modsList.all.length + ' INSTALLED';
		modsHeader.alpha = 0.96;
		add(modsHeader);

		modsGroup = new FlxTypedGroup<ModItem>();
		for (i => mod in modsList.all)
		{
			if (startMod == mod)
				curSelectedMod = i;

			var modItem:ModItem = new ModItem(mod);
			if (modsList.disabled.contains(mod))
			{
				modItem.icon.color = 0xFFFF7777;
				modItem.text.color = FlxColor.GRAY;
			}
			modsGroup.add(modItem);
		}

		var selectedMod:ModItem = modsGroup.members[curSelectedMod];
		if (selectedMod != null)
			bg.color = selectedMod.bgColor;

		var listButtonWidth:Int = sideWidth;
		var listButtonHeight:Int = 58;
		var actionY:Float = sideBottom + 12;

		buttonReload = new MenuButton(sideX, actionY, listButtonWidth, listButtonHeight,
			Language.getPhrase('reload_button', 'RELOAD'), reload);
		add(buttonReload);

		var bulkY:Float = buttonReload.y + buttonReload.bg.height + 10;
		buttonEnableAll = new MenuButton(sideX, bulkY, listButtonWidth, listButtonHeight,
			Language.getPhrase('enable_all_button', 'ENABLE ALL'), function()
		{
			buttonEnableAll.ignoreCheck = false;
			for (mod in modsGroup.members)
			{
				if (modsList.disabled.contains(mod.folder))
				{
					modsList.disabled.remove(mod.folder);
					modsList.enabled.push(mod.folder);
					mod.icon.color = FlxColor.WHITE;
					mod.text.color = FlxColor.WHITE;
				}
			}
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		});
		buttonEnableAll.bg.color = FlxColor.GREEN;
		buttonEnableAll.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				buttonEnableAll.bg.color = FlxColor.GREEN;
		};
		add(buttonEnableAll);

		buttonDisableAll = new MenuButton(sideX, bulkY, listButtonWidth, listButtonHeight,
			Language.getPhrase('disable_all_button', 'DISABLE ALL'), function()
		{
			buttonDisableAll.ignoreCheck = false;
			for (mod in modsGroup.members)
			{
				if (modsList.enabled.contains(mod.folder))
				{
					modsList.enabled.remove(mod.folder);
					modsList.disabled.push(mod.folder);
					mod.icon.color = 0xFFFF7777;
					mod.text.color = FlxColor.GRAY;
				}
			}
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		});
		buttonDisableAll.bg.color = 0xFFFF6666;
		buttonDisableAll.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
				buttonDisableAll.bg.color = 0xFFFF6666;
		};
		add(buttonDisableAll);
		checkToggleButtons();

		if (modsList.all.length < 1)
		{
			buttonDisableAll.visible = buttonDisableAll.enabled = false;
			buttonEnableAll.visible = true;

			var emptyX:Float = bgList.x + bgList.width + 24;
			var emptyWidth:Float = Math.max(1, FlxG.width - emptyX - 24);
			noModsTxt = new FlxText(emptyX, 0, emptyWidth,
				Language.getPhrase('no_mods_installed', "NO MODS INSTALLED\nPRESS {1} TO EXIT OR INSTALL A MOD", [daButton]), 48);
			noModsTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			noModsTxt.borderSize = 2;
			add(noModsTxt);
			noModsTxt.screenCenter(Y);

			var emptyInfo = new FlxText(bgList.x + 16, bgList.y + 54, bgList.width - 32,
				Language.getPhrase('no_mods_found', "No Mods found."), 16);
			emptyInfo.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT);
			add(emptyInfo);

			FlxG.autoPause = false;
			changeSelectedMod();

			var bottomBG = new FlxSprite(0, FlxG.height - footerHeight).makeGraphic(FlxG.width, Std.int(footerHeight), 0xFF111724);
			bottomBG.alpha = 0.82;
			add(bottomBG);
			var bottomText = new FlxText(0, bottomBG.y + 4, FlxG.width, Language.getPhrase('mods_leave', "Press {1} To Leave", [daButton]), 16);
			bottomText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER);
			bottomText.scrollFactor.set();
			add(bottomText);

			#if TOUCH_CONTROLS_ALLOWED
			addTouchPad('NONE', 'B');
			if (controls.mobileC)
				touchPad.alpha = 0.3;
			#end
			return super.create();
		}

		// Right-side information area: independent header, description and action dock.
		var headerHeight:Int = 148;
		bgTitle = FlxSpriteUtil.drawRoundRect(new FlxSprite(detailX, panelTop).makeGraphic(detailWidth, headerHeight, FlxColor.TRANSPARENT),
			0, 0, detailWidth, headerHeight, 20, 20, 0xFF151B29);
		bgTitle.alpha = 0.88;
		add(bgTitle);

		var descriptionY:Float = panelTop + headerHeight + 14;
		var descriptionHeight:Int = Std.int(Math.max(180, FlxG.height - descriptionY - footerHeight - 14));
		bgDescription = FlxSpriteUtil.drawRoundRect(new FlxSprite(detailX, descriptionY).makeGraphic(detailWidth, descriptionHeight, FlxColor.TRANSPARENT),
			0, 0, detailWidth, descriptionHeight, 20, 20, 0xFF151B29);
		bgDescription.alpha = 0.86;
		add(bgDescription);

		var actionDockHeight:Int = 78;
		var actionDockWidth:Int = Std.int(Math.max(1, detailWidth - 20));
		var actionDockY:Float = bgDescription.y + bgDescription.height - actionDockHeight;
		bgButtons = FlxSpriteUtil.drawRoundRect(new FlxSprite(detailX + 10, actionDockY).makeGraphic(actionDockWidth,
			actionDockHeight, FlxColor.TRANSPARENT), 0, 0, actionDockWidth, actionDockHeight, 14, 14, 0xFF0C111B);
		bgButtons.alpha = 0.78;
		add(bgButtons);

		// Header content.
		icon = new FlxSprite(bgTitle.x + 16, bgTitle.y + 16);
		icon.scale.set(0.76, 0.76);
		icon.updateHitbox();
		add(icon);

		modMetaText = new FlxText(icon.x + 132, bgTitle.y + 25, Math.max(1, detailWidth - 300), 'SELECTED MOD', 14);
		modMetaText.setFormat(Paths.font('vcr.ttf'), 14, 0xFFB8C4D8, LEFT);
		modMetaText.alpha = 0.95;
		add(modMetaText);

		modStatusText = new FlxText(bgTitle.x + detailWidth - 142, bgTitle.y + 25, 124, '', 14);
		modStatusText.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.LIME, RIGHT);
		modStatusText.alpha = 0.96;
		add(modStatusText);

		modNameInitialY = icon.y + 78;
		modName = new Alphabet(icon.x + 132, modNameInitialY, "", true);
		modName.scaleY = 0.8;
		add(modName);

		// Description text is constrained to the area above the action dock.
		modDesc = new FlxText(bgDescription.x + 18, bgDescription.y + 18, Math.max(1, bgDescription.width - 36),
			"", 21);
		modDesc.setFormat(Paths.font("vcr.ttf"), 19, FlxColor.WHITE, LEFT);
		modDesc.alpha = 0.96;
		add(modDesc);

		modRestartText = new FlxText(bgDescription.x + 18, actionDockY - 25, Math.max(1, bgDescription.width - 36),
			Language.getPhrase('mod_restart', '* Moving or Toggling On/Off this Mod will restart the game.'), 14);
		modRestartText.setFormat(Paths.font("vcr.ttf"), 14, 0xFFE0E5EF, RIGHT);
		modRestartText.alpha = 0.9;
		add(modRestartText);

		var actionSize:Int = 64;
		var actionGap:Int = 14;
		var actionRowWidth:Int = 5 * actionSize + 4 * actionGap;
		var buttonsX:Float = bgButtons.x + (bgButtons.width - actionRowWidth) / 2;
		var buttonsY:Float = bgButtons.y + 7;

		var button = new MenuButton(buttonsX, buttonsY, actionSize, actionSize, Paths.image('modsMenuButtons'),
			function() moveModToPosition(0), 54, 54);
		button.icon.animation.add('icon', [0]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		var button = new MenuButton(buttonsX + (actionSize + actionGap), buttonsY, actionSize, actionSize,
			Paths.image('modsMenuButtons'), function() moveModToPosition(curSelectedMod - 1), 54, 54);
		button.icon.animation.add('icon', [1]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		var button = new MenuButton(buttonsX + 2 * (actionSize + actionGap), buttonsY, actionSize, actionSize,
			Paths.image('modsMenuButtons'), function() moveModToPosition(curSelectedMod + 1), 54, 54);
		button.icon.animation.add('icon', [2]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		if (modsList.all.length < 2)
		{
			for (button in buttons)
				button.enabled = false;
		}

		settingsButton = new MenuButton(buttonsX + 3 * (actionSize + actionGap), buttonsY, actionSize, actionSize,
			Paths.image('modsMenuButtons'), function()
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null && curMod.settings != null && curMod.settings.length > 0)
				openSubState(new ModSettingsSubState(curMod.settings, curMod.folder, curMod.name));
		}, 54, 54);
		settingsButton.icon.animation.add('icon', [3]);
		settingsButton.icon.animation.play('icon', true);
		add(settingsButton);
		buttons.push(settingsButton);

		var toggleButton = new MenuButton(buttonsX + 4 * (actionSize + actionGap), buttonsY, actionSize, actionSize,
			Paths.image('modsMenuButtons'), function()
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod == null)
				return;
			var folder:String = curMod.folder;
			if (!modsList.disabled.contains(folder))
			{
				modsList.enabled.remove(folder);
				modsList.disabled.push(folder);
			}
			else
			{
				modsList.disabled.remove(folder);
				modsList.enabled.push(folder);
			}
			curMod.icon.color = modsList.disabled.contains(folder) ? 0xFFFF7777 : FlxColor.WHITE;
			curMod.text.color = modsList.disabled.contains(folder) ? FlxColor.GRAY : FlxColor.WHITE;
			if (curMod.mustRestart)
				waitingToRestart = true;
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		}, 54, 54);
		toggleButton.icon.animation.add('icon', [4]);
		toggleButton.icon.animation.play('icon', true);
		add(toggleButton);
		buttons.push(toggleButton);
		toggleButton.focusChangeCallback = function(focus:Bool)
		{
			if (!focus && modsGroup.members[curSelectedMod] != null)
				toggleButton.bg.color = modsList.enabled.contains(modsGroup.members[curSelectedMod].folder) ? FlxColor.GREEN : 0xFFFF6666;
		};

		var current:ModItem = modsGroup.members[curSelectedMod];
		settingsButton.enabled = current != null && current.settings != null && current.settings.length > 0;

		add(modsGroup);
		_lastControllerMode = controls.controllerMode;
		changeSelectedMod();

		var bottomBG = new FlxSprite(0, FlxG.height - footerHeight).makeGraphic(FlxG.width, Std.int(footerHeight), 0xFF111724);
		bottomBG.alpha = 0.82;
		add(bottomBG);
		var bottomText = new FlxText(0, bottomBG.y + 4, FlxG.width, Language.getPhrase('mods_leave', "Press {1} To Leave", [daButton]), 16);
		bottomText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER);
		bottomText.scrollFactor.set();
		add(bottomText);

		#if TOUCH_CONTROLS_ALLOWED
		// The list and action buttons are directly touchable. Only keep the
		// Back button; the old UP_DOWN pad and -215px group shift covered the UI.
		addTouchPad('NONE', 'B');
		if (controls.mobileC)
			touchPad.alpha = 0.3;
		#end

		super.create();
	}

	var nextAttempt:Float = 1;
	var holdingMod:Bool = false;
	var mouseOffsets:FlxPoint = new FlxPoint();
	var holdingElapsed:Float = 0;
	var gottaClickAgain:Bool = false;

	var holdTime:Float = 0;
	var exiting:Bool = false;

	override function update(elapsed:Float)
	{
		if (controls.BACK && hoveringOnMods && !exiting)
		{
			exiting = true;
			saveTxt();

			FlxG.sound.play(Paths.sound('cancelMenu'));
			if (waitingToRestart)
			{
				// MusicBeatState.switchState(new TitleState());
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

		if (controls.UI_DOWN_R || controls.UI_UP_R)
			holdTime = 0;

		if (modsList.all.length > 0)
		{
			if (controls.controllerMode && holdingMod)
			{
				holdingMod = false;
				holdingElapsed = 0;
				updateItemPositions();
			}

			var lastMode = hoveringOnMods;
			if (modsList.all.length > 1)
			{
				if (FlxG.mouse.justPressed) // !controls.mobileC && 
				{
					for (i in centerMod - 2...centerMod + 3)
					{
						var mod = modsGroup.members[i];
						if (mod != null && mod.visible && FlxG.mouse.overlaps(mod))
						{
							hoveringOnMods = true;
							var button = getButton();
							button.ignoreCheck = button.onFocus = false;
							mouseOffsets.x = FlxG.mouse.x - mod.x;
							mouseOffsets.y = FlxG.mouse.y - mod.y;
							curSelectedMod = i;
							changeSelectedMod();
							break;
						}
					}
					hoveringOnMods = true;
					var button = getButton();
					button.ignoreCheck = button.onFocus = false;
					gottaClickAgain = false;
				}

				if (hoveringOnMods)
				{
					var shiftMult:Int = (FlxG.keys.pressed.SHIFT
						|| FlxG.gamepads.anyPressed(LEFT_SHOULDER)
						|| FlxG.gamepads.anyPressed(RIGHT_SHOULDER)) ? 4 : 1;
					if (controls.UI_DOWN_P)
						changeSelectedMod(shiftMult);
					else if (controls.UI_UP_P)
						changeSelectedMod(-shiftMult);
					else if (FlxG.mouse.wheel != 0)
						changeSelectedMod(-FlxG.mouse.wheel * shiftMult, true);
					else if (FlxG.keys.justPressed.HOME
						|| FlxG.keys.justPressed.END
						|| FlxG.gamepads.anyJustPressed(LEFT_TRIGGER)
						|| FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
					{
						if (FlxG.keys.justPressed.END || FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
							curSelectedMod = modsList.all.length - 1;
						else
							curSelectedMod = 0;
						changeSelectedMod();
					}
					else if (controls.UI_UP || controls.UI_DOWN)
					{
						var lastHoldTime:Float = holdTime;
						holdTime += elapsed;
						if (holdTime > 0.5 && Math.floor(lastHoldTime * 8) != Math.floor(holdTime * 8))
							changeSelectedMod(shiftMult * (controls.UI_UP ? -1 : 1));
					}
					else if (FlxG.mouse.pressed  && !gottaClickAgain) //&& !controls.mobileC
					{
						var curMod:ModItem = modsGroup.members[curSelectedMod];
						if (curMod != null)
						{
							if (!holdingMod && FlxG.mouse.justMoved && FlxG.mouse.overlaps(curMod))
								holdingMod = true;

							if (holdingMod)
							{
								var moved:Bool = false;
								for (i in centerMod - 2...centerMod + 3)
								{
									var mod = modsGroup.members[i];
									if (mod != null && mod.visible && FlxG.mouse.overlaps(mod) && curSelectedMod != i)
									{
										moveModToPosition(i);
										moved = true;
										break;
									}
								}

								if (!moved)
								{
									var factor:Float = -1;
									if (FlxG.mouse.y < bgList.y)
										factor = Math.abs(Math.max(0.2, Math.min(0.5, 0.5 - (bgList.y - FlxG.mouse.y) / 100)));
									else if (FlxG.mouse.y > bgList.y + bgList.height)
										factor = Math.abs(Math.max(0.2, Math.min(0.5, 0.5 - (FlxG.mouse.y - bgList.y - bgList.height) / 100)));

									if (factor >= 0)
									{
										holdingElapsed += elapsed;
										if (holdingElapsed >= factor)
										{
											holdingElapsed = 0;
											var newPos = curSelectedMod;
											if (FlxG.mouse.y < bgList.y)
												newPos--;
											else
												newPos++;
											moveModToPosition(Std.int(Math.max(0, Math.min(modsGroup.length - 1, newPos))));
										}
									}
								}
								curMod.x = FlxG.mouse.x - mouseOffsets.x;
								curMod.y = FlxG.mouse.y - mouseOffsets.y;
							}
						}
					}
					else if (FlxG.mouse.justReleased && holdingMod) //&& !controls.mobileC 
					{
						holdingMod = false;
						holdingElapsed = 0;
						updateItemPositions();
					}
				}
			}

			if (lastMode == hoveringOnMods)
			{
				if (hoveringOnMods)
				{
					if (controls.UI_RIGHT_P)
					{
						hoveringOnMods = false;
						var button = getButton();
						button.ignoreCheck = button.onFocus = false;
						curSelectedButton = 0;
						changeSelectedButton();
					}
				}
				else
				{
					if (controls.BACK)
					{
						hoveringOnMods = true;
						var button = getButton();
						button.ignoreCheck = button.onFocus = false;
						changeSelectedMod();
					}
					else if (controls.ACCEPT_P)
					{
						var button = getButton();
						if (button.onClick != null)
							button.onClick();
					}
					else if (curSelectedButton < 0)
					{
						if (controls.UI_UP_P)
						{
							switch (curSelectedButton)
							{
								case -2:
									curSelectedMod = 0;
									hoveringOnMods = true;
									var button = getButton();
									button.ignoreCheck = button.onFocus = false;
									changeSelectedMod();
								case -1:
									changeSelectedButton(-1);
							}
						}
						else if (controls.UI_DOWN_P)
						{
							switch (curSelectedButton)
							{
								case -2:
									changeSelectedButton(1);
								case -1:
									curSelectedMod = 0;
									hoveringOnMods = true;
									var button = getButton();
									button.ignoreCheck = button.onFocus = false;
									changeSelectedMod();
							}
						}
						else if (controls.UI_RIGHT_P)
						{
							var button = getButton();
							button.ignoreCheck = button.onFocus = false;
							curSelectedButton = 0;
							changeSelectedButton();
						}
					}
					else if (controls.UI_LEFT_P)
						changeSelectedButton(-1);
					else if (controls.UI_RIGHT_P)
						changeSelectedButton(1);
				}
			}
		}
		else
		{
			noModsSine += 180 * elapsed;
			noModsTxt.alpha = 1 - Math.sin((Math.PI * noModsSine) / 180);

			// Keep refreshing mods list every 2 seconds until you add a mod on the folder
			nextAttempt -= elapsed;
			if (nextAttempt < 0)
			{
				nextAttempt = 1;
				@:privateAccess
				Mods.updateModList();
				modsList = Mods.parseList();
				if (modsList.all.length > 0)
				{
					trace('mod(s) found! reloading');
					reload();
				}
			}
		}
		super.update(elapsed);
	}

	function changeSelectedButton(add:Int = 0)
	{
		var max = buttons.length - 1;

		var button = getButton();
		button.ignoreCheck = button.onFocus = false;

		curSelectedButton += add;
		if (curSelectedButton < -2)
			curSelectedButton = -2;
		else if (curSelectedButton > max)
			curSelectedButton = max;

		var button = getButton();
		button.ignoreCheck = button.onFocus = true;

		var curMod:ModItem = modsGroup.members[curSelectedMod];
		if (curMod != null)
			curMod.selectBg.visible = false;
		if (curSelectedButton < 0)
		{
			bgButtons.color = FlxColor.BLACK;
			bgButtons.alpha = 0.2;
		}
		else
		{
			bgButtons.color = FlxColor.WHITE;
			bgButtons.alpha = 0.8;
		}

		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function getButton()
	{
		switch (curSelectedButton)
		{
			case -2:
				return buttonReload;
			case -1:
				return buttonEnableAll.enabled ? buttonEnableAll : buttonDisableAll;
		}

		if (modsList.all.length < 1)
			return buttonReload; // prevent possible crash from my irresponsibility
		return buttons[Std.int(Math.max(0, Math.min(buttons.length - 1, curSelectedButton)))];
	}

	function changeSelectedMod(add:Int = 0, isMouseWheel:Bool = false)
	{
		var max = modsList.all.length - 1;
		if (max < 0)
			return;

		if (hoveringOnMods)
		{
			var button = getButton();
			button.ignoreCheck = button.onFocus = false;
		}

		var lastSelected = curSelectedMod;
		curSelectedMod += add;

		var limited:Bool = false;
		if (curSelectedMod < 0)
		{
			curSelectedMod = 0;
			limited = true;
		}
		else if (curSelectedMod > max)
		{
			curSelectedMod = max;
			limited = true;
		}

		if (!controls.mobileC && !isMouseWheel && limited && Math.abs(add) == 1)
		{
			if (add < 0) // pressed up on first mod
			{
				curSelectedMod = lastSelected;
				hoveringOnMods = false;
				curSelectedButton = -1;
				changeSelectedButton();
				return;
			}
			else // pressed down on last mod
			{
				curSelectedMod = lastSelected;
				hoveringOnMods = false;
				curSelectedButton = -2;
				changeSelectedButton();
				return;
			}
		}

		holdingMod = false;
		holdingElapsed = 0;
		gottaClickAgain = true;
		updateModDisplayData();
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);

		if (hoveringOnMods)
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null)
				curMod.selectBg.visible = true;
			bgButtons.color = FlxColor.BLACK;
			bgButtons.alpha = 0.2;
		}
	}

	function updateModDisplayData()
	{
		var curMod:ModItem = modsGroup.members[curSelectedMod];
		if (curMod == null)
			return;

		FlxTween.cancelTweensOf(bg);
		FlxTween.color(bg, 1, bg.color, curMod.bgColor);

		if (Math.abs(centerMod - curSelectedMod) > 2)
		{
			if (centerMod < curSelectedMod)
				centerMod = curSelectedMod - 2;
			else
				centerMod = curSelectedMod + 2;
		}
		updateItemPositions();

		icon.loadGraphic(curMod.icon.graphic, true, 150, 150);
		icon.antialiasing = curMod.icon.antialiasing;

		if (curMod.totalFrames > 0)
		{
			icon.animation.add("icon", [for (i in 0...curMod.totalFrames) i], curMod.iconFps);
			icon.animation.play("icon");
			icon.animation.curAnim.curFrame = curMod.icon.animation.curAnim.curFrame;
		}

		if (modName.scaleX != 0.8)
			modName.setScale(0.8);
		modName.text = curMod.name;
		var newScale = Math.min(Math.max(120, bgTitle.width - 220) / (modName.width / 0.8), 0.8);
		modName.setScale(newScale, Math.min(newScale * 1.35, 0.8));
		modName.y = modNameInitialY - (modName.height / 2);
		modRestartText.visible = curMod.mustRestart;
		modDesc.text = curMod.desc;
		modMetaText.text = 'SELECTED MOD  /  ' + curMod.folder;
		var modEnabled:Bool = !modsList.disabled.contains(curMod.folder);
		modStatusText.text = modEnabled ? 'ENABLED' : 'DISABLED';
		modStatusText.color = modEnabled ? FlxColor.LIME : 0xFFFF7777;

		for (button in buttons)
			if (button.focusChangeCallback != null)
				button.focusChangeCallback(button.onFocus);
		settingsButton.enabled = (curMod.settings != null && curMod.settings.length > 0);
	}

	var centerMod:Int = 2;

	function updateItemPositions()
	{
		var maxVisible = Math.max(4, centerMod + 2);
		var minVisible = Math.max(0, centerMod - 2);
		for (i => mod in modsGroup.members)
		{
			if (mod == null)
			{
				trace('Mod #$i is null, maybe it was ' + modsList.all[i]);
				continue;
			}

			var isVisible:Bool = (i >= minVisible && i <= maxVisible);
			mod.visible = isVisible;
			// Skip updating offscreen mod groups and their animated icons.
			mod.active = isVisible;
			mod.x = bgList.x + 10;
			mod.y = bgList.y + 48 + (80 * (i - centerMod + 2));

			mod.alpha = 0.6;
			if (i == curSelectedMod)
				mod.alpha = 1;
			mod.selectBg.visible = (i == curSelectedMod && hoveringOnMods);
		}
	}

	var waitingToRestart:Bool = false;

	function moveModToPosition(?mod:String = null, position:Int = 0)
	{
		if (mod == null)
			mod = modsList.all[curSelectedMod];
		if (position >= modsList.all.length)
			position = 0;
		else if (position < 0)
			position = modsList.all.length - 1;

		trace('Moved mod $mod to position $position');
		var id:Int = modsList.all.indexOf(mod);
		if (position == id)
			return;

		var curMod:ModItem = modsGroup.members[id];
		if (curMod == null)
			return;

		if (curMod.mustRestart || modsGroup.members[position].mustRestart)
			waitingToRestart = true;

		modsGroup.remove(curMod, true);
		modsList.all.remove(mod);
		// if(position > id) position--;
		modsGroup.insert(position, curMod);
		modsList.all.insert(position, mod);

		curSelectedMod = position;
		updateModDisplayData();
		updateItemPositions();

		if (!hoveringOnMods)
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null)
				curMod.selectBg.visible = false;
		}
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function checkToggleButtons()
	{
		var anyDisabledMods = modsList.disabled.length > 0;
		buttonEnableAll.visible = buttonEnableAll.enabled = buttonEnableAll.active = anyDisabledMods;
		buttonDisableAll.visible = buttonDisableAll.enabled = buttonDisableAll.active = !anyDisabledMods;
	}

	function reload()
	{
		saveTxt();
		FlxG.autoPause = ClientPrefs.data.autoPause;
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;
		var curMod:ModItem = modsGroup.members[curSelectedMod];
		MusicBeatState.switchState(new ModsMenuState(curMod != null ? curMod.folder : null));
	}

	function saveTxt()
	{
		var fileStr:String = '';
		for (mod in modsList.all)
		{
			if (mod.trim().length < 1)
				continue;

			if (fileStr.length > 0)
				fileStr += '\n';

			var on = '1';
			if (modsList.disabled.contains(mod))
				on = '0';
			fileStr += '$mod|$on';
		}

		var path:String = StorageUtil.getStorageDirectory()+'/modsList.txt';
		try{
			File.saveContent(path, fileStr);
		}
		catch(x:Exception){} // In case you don't move it from AppTranslocation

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

	// options
	public var name:String = 'Unknown Mod';
	public var desc:String = 'No description provided.';
	public var iconFps:Int = 10;
	public var bgColor:FlxColor = 0xFF665AFF;
	public var pack:Dynamic = null;
	public var folder:String = 'unknownMod';
	public var mustRestart:Bool = false;
	public var settings:Array<Dynamic> = null;

	public function new(folder:String)
	{
		super();

		this.folder = folder;
		pack = Mods.getPack(folder);

		var path:String = Paths.mods('$folder/data/settings.json');
		if (NativeFileSystem.exists(path))
		{
			try
			{
				// trace('trying to load settings: $folder');
				settings = tjson.TJSON.parse(File.getContent(path));
			}
			catch (e:Dynamic)
			{
				var errorTitle = 'Mod name: ' + Mods.currentModDirectory;
				var errorMsg = 'An error occurred: $e';
				CoolUtil.showPopUp(errorMsg, errorTitle);
			}
		}

		var cardBg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(320, 76, FlxColor.TRANSPARENT), 0, 0, 320, 76, 14, 14, 0xFF171D2B);
		cardBg.alpha = 0.62;
		add(cardBg);

		selectBg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(320, 76, FlxColor.TRANSPARENT), 0, 0, 320, 76, 14, 14, FlxColor.WHITE);
		selectBg.alpha = 0.18;
		selectBg.visible = false;
		add(selectBg);

		icon = new FlxSprite(5, 5);
		icon.antialiasing = ClientPrefs.data.antialiasing;
		add(icon);

		text = new FlxText(95, 38, 215, "", 16);
		text.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.y -= Std.int(text.height / 2);
		add(text);

		var isPixel = false;
		var file:String = Paths.mods('$folder/pack.png');
		if (!NativeFileSystem.exists(file))
		{
			file = Paths.mods('$folder/pack-pixel.png');
			isPixel = true;
		}

		var bmp:BitmapData = NativeFileSystem.getBitmap(file);	

		if (bmp != null)
		{
			icon.loadGraphic(CacheSystem.cacheBitmap(file, bmp), true, 150, 150);
			if (isPixel)
				icon.antialiasing = false;
		}
		else{
			isPixel = false;
			icon.loadGraphic(Paths.image('unknownMod'), true, 150, 150);
		}
		icon.scale.set(0.5, 0.5);
		icon.updateHitbox();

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
				this.bgColor = FlxColor.fromRGB(pack.color[0] != null ? pack.color[0] : 170, pack.color[1] != null ? pack.color[1] : 0,
					pack.color[2] != null ? pack.color[2] : 255);
			}
			this.mustRestart = (pack.restart == true);
		}
		text.text = this.name;

		if (bmp != null)
		{
			totalFrames = Math.floor(bmp.width / 150) * Math.floor(bmp.height / 150);
			icon.animation.add("icon", [for (i in 0...totalFrames) i], iconFps);
			icon.animation.play("icon");
		}
		selectBg.scale.set(width + 5, height + 5);
		selectBg.updateHitbox();
	}
}

class MenuButton extends FlxSpriteGroup
{
	public var bg:FlxSprite;
	public var textOn:Alphabet;
	public var textOff:Alphabet;
	public var icon:FlxSprite;
	public var onClick:Void->Void = null;
	public var enabled(default, set):Bool = true;
	private var skipThisFrame:Bool = false;
	// A touch is consumed once per contact, preventing held fingers or
	// unrelated simultaneous touches from repeatedly activating this button.
	private var touchPressLatched:Bool = false;

	public function new(x:Float, y:Float, width:Int, height:Int, ?text:String = null, ?img:FlxGraphic = null, onClick:Void->Void = null, animWidth:Int = 0,
			animHeight:Int = 0)
	{
		super(x, y);

		bg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(width, height, FlxColor.TRANSPARENT), 0, 0, width, height, 18, 18, 0xFF171D2B);
		bg.color = 0xFF171D2B;
		add(bg);

		if (text != null)
		{
			textOn = new Alphabet(0, 0, "", false);
			textOn.setScale(0.6);
			textOn.text = text;
			textOn.alpha = 0.6;
			textOn.visible = false;
			centerOnBg(textOn);
			textOn.y -= 30;
			add(textOn);

			textOff = new Alphabet(0, 0, "", true);
			textOff.setScale(0.52);
			textOff.text = text;
			textOff.alpha = 0.6;
			centerOnBg(textOff);
			add(textOff);
		}
		else if (img != null)
		{
			icon = new FlxSprite();
			if (animWidth > 0 || animHeight > 0)
				icon.loadGraphic(img, true, animWidth, animHeight);
			else
				icon.loadGraphic(img);
			centerOnBg(icon);
			add(icon);
		}

		this.onClick = onClick;
		setButtonVisibility(false);
	}

	public var focusChangeCallback:Bool->Void = null;
	public var onFocus(default, set):Bool = false;
	public var ignoreCheck:Bool = false;

	private var _needACheck:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (!enabled)
		{
			onFocus = false;
			touchPressLatched = false;
			return;
		}

		if (Controls.instance.mobileC)
		{
			var touchInside:Bool = false;
			if (!ignoreCheck)
				onFocus = TouchUtil.overlaps(this);

			// Match the press edge to the same touch that overlaps this button.
			// TouchUtil.justPressed is global, so it can pair one finger's press
			// with another finger hovering over a different control.
			for (touch in FlxG.touches.list)
			{
				if (touch != null && touch.overlaps(this))
				{
					touchInside = true;
					if (touch.justPressed && !touchPressLatched && onClick != null && !skipThisFrame)
					{
						touchPressLatched = true;
						onClick();
					}
				}
			}
			if (!touchInside)
				touchPressLatched = false;

			if (_needACheck)
			{
				_needACheck = false;
				setButtonVisibility(TouchUtil.overlaps(this));
			}
		}
		else{

			if (!ignoreCheck && !Controls.instance.controllerMode && FlxG.mouse.justMoved && FlxG.mouse.visible)
				onFocus = FlxG.mouse.overlaps(this);

			if (onFocus && onClick != null && !skipThisFrame &&  FlxG.mouse.justPressed)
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

	function set_onFocus(newValue:Bool)
	{
		var lastFocus:Bool = onFocus;
		onFocus = newValue;
		if (onFocus != lastFocus && enabled)
			setButtonVisibility(onFocus);
		return newValue;
	}

	function set_enabled(newValue:Bool)
	{
		enabled = newValue;
		skipThisFrame = true;
		setButtonVisibility(false);
		alpha = enabled ? 1 : 0.4;

		_needACheck = enabled;
		return newValue;
	}

	public function setButtonVisibility(focusVal:Bool)
	{
		alpha = 1;
		bg.color = focusVal ? 0xFFEAF0FF : 0xFF171D2B;
		bg.alpha = focusVal ? 0.86 : 0.76;

		var focusAlpha = focusVal ? 1 : 0.6;
		if (textOn != null && textOff != null)
		{
			textOn.alpha = textOff.alpha = focusAlpha;
			textOn.visible = focusVal;
			textOff.visible = !focusVal;
		}
		else if (icon != null)
		{
			icon.alpha = focusAlpha;
			icon.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
		}

		if (!enabled)
			alpha = 0.4;
		if (focusChangeCallback != null)
			focusChangeCallback(focusVal);
	}

	public function centerOnBg(spr:FlxSprite)
	{
		spr.x = bg.width / 2 - spr.width / 2;
		spr.y = bg.height / 2 - spr.height / 2;
	}
}
