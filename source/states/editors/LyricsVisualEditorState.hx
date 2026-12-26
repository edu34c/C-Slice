package states.editors;

import backend.Mods;
import backend.Paths;
import backend.ui.PsychUIButton;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import haxe.Json;
import mikolka.funkin.custom.NativeFileSystem;
import objects.LyricsDisplay;
import objects.LyricsVisualStyle;
import flash.media.Sound;
import StringTools;
import objects.LyricsAudioPreview;

/**
 * Visual-only lyrics editor.
 * It reuses LyricsDisplay for both preview and gameplay so animation/layout changes
 * are previewed by the same renderer that PlayState uses.
 *
 */
class LyricsVisualEditorState extends MusicBeatState
{
	static final TEXT_COLORS:Array<Int> = [0xFFFFFFFF, 0xFF8EDBFF, 0xFFFF9BCB, 0xFFFFD978, 0xFF9BF0B1, 0xFFB8A1FF];
	static final TEXT_COLOR_NAMES:Array<String> = ["WHITE", "CYAN", "PINK", "GOLD", "MINT", "VIOLET"];
	static final OUTLINE_COLORS:Array<Int> = [0xFF000000, 0xFF263445, 0xFF4D3157, 0xFFFFFFFF, 0xFF203C61];
	static final OUTLINE_COLOR_NAMES:Array<String> = ["BLACK", "BLUE GRAY", "PLUM", "WHITE", "NAVY"];
	static final BACKGROUND_COLORS:Array<Int> = [0xFF000000, 0xFF17212B, 0xFF263445, 0xFF4D3157, 0xFFFFFFFF];
	static final BACKGROUND_COLOR_NAMES:Array<String> = ["BLACK", "DARK", "BLUE GRAY", "PLUM", "WHITE"];
	static final IN_ANIMATIONS:Array<String> = ["NONE", "FADE", "SLIDE LEFT", "SLIDE RIGHT", "SLIDE UP", "REVEAL"];
	static final OUT_ANIMATIONS:Array<String> = ["NONE", "FADE", "SLIDE LEFT", "SLIDE RIGHT", "SLIDE DOWN", "REVEAL"];
	static final ALIGNMENTS:Array<String> = ["LEFT", "CENTER", "RIGHT"];
	static final VERTICAL_POSITIONS:Array<String> = ["TOP", "CENTER", "BOTTOM"];

	var previousModDirectory:String = "";
	var selectedMod:String = "";
	var selectedSong:String = "";
	var selectedFileType:String = "lyrics";
	var loadedLyricsPath:String = null;
	var fileTypeButton:PsychUIButton;
	var themeFileButton:PsychUIButton;
	var mods:Array<String> = [];
	var songs:Array<String> = [];
	var modIndex:Int = 0;
	var songIndex:Int = 0;

	var entries:Array<Dynamic> = [];
	var style:LyricsVisualStyle;
	var lastSavedStyleSnapshot:String = "";
	var audio:FlxSound;
	var audioPlaying:Bool = false;
	var audioLength:Float = 0;
	var audioPreview:LyricsAudioPreview;
	var instToggle:PsychUIButton;
	var voiceToggle:PsychUIButton;
	var voice2Toggle:PsychUIButton;

	var modNameText:FlxText;
	var songNameText:FlxText;
	var statusText:FlxText;
	var previewMessage:FlxText;
	var currentTimeText:FlxText;
	var durationText:FlxText;
	var progressFill:FlxSprite;
	var progressWidth:Int = 1;
	var lastDisplayedAudioTime:Int = -1;
	var lastDisplayedAudioLength:Int = -1;
	var lastRenderedProgressWidth:Int = -1;
	var playButton:PsychUIButton;
	var textColorButton:PsychUIButton;
	var outlineColorButton:PsychUIButton;
	var sizeMinusButton:PsychUIButton;
	var sizePlusButton:PsychUIButton;
	var outlineMinusButton:PsychUIButton;
	var outlinePlusButton:PsychUIButton;
	var alignmentButton:PsychUIButton;
	var verticalButton:PsychUIButton;
	var xMinusButton:PsychUIButton;
	var xPlusButton:PsychUIButton;
	var yMinusButton:PsychUIButton;
	var yPlusButton:PsychUIButton;
	var inAnimationButton:PsychUIButton;
	var outAnimationButton:PsychUIButton;
	var inDurationMinusButton:PsychUIButton;
	var inDurationPlusButton:PsychUIButton;
	var outDurationMinusButton:PsychUIButton;
	var outDurationPlusButton:PsychUIButton;
	var previewDisplay:LyricsDisplay;
	var fontButton:PsychUIButton;
	var textOpacityValueText:FlxText;
	var backgroundOpacityValueText:FlxText;
	var textOpacityMinusButton:PsychUIButton;
	var textOpacityPlusButton:PsychUIButton;
	var backgroundToggleButton:PsychUIButton;
	var backgroundColorButton:PsychUIButton;
	var backgroundOpacityMinusButton:PsychUIButton;
	var backgroundOpacityPlusButton:PsychUIButton;
	var availableFonts:Array<String> = [];

	var toastPanel:FlxSprite;
	var toastTitle:FlxText;
	var toastDetail:FlxText;
	var toastAge:Float = 0;
	var toastTargetY:Float = 0;

	var exitPromptOpen:Bool = false;
	var exitPromptOverlay:FlxSprite;
	var exitPromptTouchBlockers:Array<PsychUIButton> = [];
	var exitPromptPanel:FlxSprite;
	var exitPromptTitle:FlxText;
	var exitPromptDetail:FlxText;
	var exitPromptKeepButton:PsychUIButton;
	var exitPromptExitButton:PsychUIButton;
	var exitPromptBlocked:Array<Dynamic> = [];

	override public function create()
	{
		super.create();
		FlxG.mouse.visible = true;
		previousModDirectory = Mods.currentModDirectory;
		createInterface();
		loadAvailableMods();
	}

	function createInterface():Void
	{
		var screenW = FlxG.width;
		var screenH = FlxG.height;
		var margin = 22;
		var fullW = screenW - margin * 2;
		var previewY = 124;
		var previewH = Std.int(screenH * 0.30);
		var controlsY = previewY + previewH + 10;
		var playerY = screenH - 76;
		var controlsH = playerY - controlsY - 10;
		var rowGap = Std.int(Math.max(34, (controlsH - 24) / 5));

		var bg = new FlxSprite().makeGraphic(1, 1, 0xFF101720);
		bg.setGraphicSize(screenW, screenH);
		bg.updateHitbox();
		bg.scrollFactor.set();
		add(bg);

		var title = addLabel(margin, 12, fullW - 130, "C-SLICE  /  LYRICS VISUAL EDITOR", 24, FlxColor.WHITE, LEFT);
		title.borderSize = 1;
		addButton(screenW - 112, 12, "BACK", onBack, 88, 34);

		addButton(margin, 50, "< MOD", function() changeMod(-1), 76, 31);
		modNameText = addLabel(margin + 84, 55, Std.int(fullW * 0.26), "No mod selected", 16, 0xFFE3EAF2, LEFT);
		addButton(margin + Std.int(fullW * 0.39), 50, "MOD >", function() changeMod(1), 76, 31);

		var songControlsX = margin + Std.int(fullW * 0.50);
		addButton(songControlsX, 50, "< SONG", function() changeSong(-1), 82, 31);
		songNameText = addLabel(songControlsX + 90, 55, Std.int(fullW * 0.22), "No song loaded", 16, 0xFFE3EAF2, LEFT);
		addButton(screenW - margin - 172, 50, "SONG >", function() changeSong(1), 76, 31);
		addButton(screenW - margin - 88, 50, "RELOAD", reloadSong, 88, 31);
		fileTypeButton = addButton(margin + 10, 87, "TYPE: LYRICS", toggleFileType, 142, 28);
		fileTypeButton.text.setFormat(Paths.font("vcr.ttf"), 11, FlxColor.WHITE, CENTER);
		instToggle = addButton(screenW - margin - 174, 87, "INST ✓", toggleInstAudio, 52, 28);
		voiceToggle = addButton(screenW - margin - 118, 87, "V1 ✓", function() toggleVoiceAudio(0), 52, 28);
		voice2Toggle = addButton(screenW - margin - 62, 87, "V2 ✓", function() toggleVoiceAudio(1), 52, 28);
		voiceToggle.visible = false;
		voice2Toggle.visible = false;

		addPanel(margin, previewY, fullW, previewH, 0xCC202A35);
		addLabel(margin + 12, previewY + 8, 180, "LIVE PREVIEW", 14, 0xFF9FC8FF, LEFT);
		statusText = addLabel(margin + 190, previewY + 9, fullW - 205, "Load lyrics-<song>.json or subtitles-<song>.json to preview.", 12, 0xFFB9C7D5, LEFT);
		previewMessage = addLabel(margin + 20, previewY + Std.int(previewH * 0.45), fullW - 40,
			"LOAD A SONG WITH LYRICS TO START PREVIEW", 17, 0xFF8292A4, CENTER);
		previewMessage.visible = true;

		addPanel(margin, controlsY, fullW, controlsH, 0xCC202A35);
		addLabel(margin + 12, controlsY + 4, fullW - 24, "STYLE CONTROLS  /  SAVE THEME IN FILE OR SAVE CHANGES GLOBALLY", 12, 0xFF9FC8FF, LEFT);

		var y1 = controlsY + 25;
		textColorButton = addButton(margin + 10, y1, "TEXT: WHITE", cycleTextColor, 142, 30);
		outlineColorButton = addButton(margin + 160, y1, "EDGE: BLACK", cycleOutlineColor, 142, 30);
		addLabel(margin + 312, y1 + 7, 46, "SIZE", 12, 0xFFB9C7D5, CENTER);
		sizeMinusButton = addButton(margin + 358, y1, "-", function() adjustSize(-2), 34, 30);
		sizePlusButton = addButton(margin + 396, y1, "+", function() adjustSize(2), 34, 30);
		addLabel(margin + 438, y1 + 7, 48, "EDGE", 12, 0xFFB9C7D5, CENTER);
		outlineMinusButton = addButton(margin + 486, y1, "-", function() adjustOutline(-1), 34, 30);
		outlinePlusButton = addButton(margin + 524, y1, "+", function() adjustOutline(1), 34, 30);

		var y2 = y1 + rowGap;
		alignmentButton = addButton(margin + 10, y2, "ALIGN: CENTER", cycleAlignment, 132, 30);
		verticalButton = addButton(margin + 150, y2, "VERT: BOTTOM", cycleVertical, 132, 30);
		addLabel(margin + 293, y2 + 7, 22, "X", 12, 0xFFB9C7D5, CENTER);
		xMinusButton = addButton(margin + 316, y2, "-", function() adjustOffset(true, -12), 34, 30);
		xPlusButton = addButton(margin + 354, y2, "+", function() adjustOffset(true, 12), 34, 30);
		addLabel(margin + 398, y2 + 7, 22, "Y", 12, 0xFFB9C7D5, CENTER);
		yMinusButton = addButton(margin + 422, y2, "-", function() adjustOffset(false, -12), 34, 30);
		yPlusButton = addButton(margin + 460, y2, "+", function() adjustOffset(false, 12), 34, 30);

		var y3 = y2 + rowGap;
		inAnimationButton = addButton(margin + 10, y3, "IN: NONE", cycleInAnimation, 132, 30);
		outAnimationButton = addButton(margin + 150, y3, "OUT: NONE", cycleOutAnimation, 132, 30);
		addLabel(margin + 294, y3 + 7, 46, "IN", 12, 0xFFB9C7D5, CENTER);
		inDurationMinusButton = addButton(margin + 340, y3, "-", function() adjustDuration(true, -0.05), 34, 30);
		inDurationPlusButton = addButton(margin + 378, y3, "+", function() adjustDuration(true, 0.05), 34, 30);
		addLabel(margin + 422, y3 + 7, 54, "OUT", 12, 0xFFB9C7D5, CENTER);
		outDurationMinusButton = addButton(margin + 474, y3, "-", function() adjustDuration(false, -0.05), 34, 30);
		outDurationPlusButton = addButton(margin + 512, y3, "+", function() adjustDuration(false, 0.05), 34, 30);

		var y4 = y3 + rowGap;
		addButton(margin + 10, y4, "RESET", resetStyle, 78, 29);
		fontButton = addButton(margin + 96, y4, "FONT: VCR", cycleFont, Std.int(Math.min(150, fullW * 0.28)), 29);
		var themeButtonX = screenW - margin - 274;
		themeFileButton = addButton(themeButtonX, y4, "SAVE THEME IN FILE", function() { saveThemeInFile(); }, 138, 29);
		addButton(screenW - margin - 132, y4, "SAVE CHANGES", function() { saveChanges(); }, 122, 29);
		var themeHint = fullW > 700 ? "Save theme configuration directly in the .json" : "JSON THEME";
		addLabel(margin + 260, y4 + 7, Math.max(45, fullW - 550), themeHint, 8, 0xFF98A7B7, LEFT);

		var y5 = y4 + rowGap;
		textOpacityValueText = addLabel(margin + 10, y5 + 7, 104, "TEXT 100%", 11, 0xFFB9C7D5, LEFT);
		textOpacityMinusButton = addButton(margin + 116, y5, "-", function() adjustTextOpacity(-0.1), 36, 29);
		textOpacityPlusButton = addButton(margin + 156, y5, "+", function() adjustTextOpacity(0.1), 36, 29);
		backgroundToggleButton = addButton(margin + 210, y5, "BG: OFF", toggleBackground, 82, 29);
		backgroundColorButton = addButton(margin + 300, y5, "BG: BLACK", cycleBackgroundColor, 112, 29);
		backgroundOpacityValueText = addLabel(margin + 425, y5 + 7, 94, "BG 55%", 11, 0xFFB9C7D5, LEFT);
		backgroundOpacityMinusButton = addButton(margin + 520, y5, "-", function() adjustBackgroundOpacity(-0.1), 36, 29);
		backgroundOpacityPlusButton = addButton(margin + 560, y5, "+", function() adjustBackgroundOpacity(0.1), 36, 29);


		var playerH = screenH - playerY;
		addPanel(margin, playerY, fullW, playerH - 8, 0xCC202A35);
		addButton(margin + 10, playerY + 9, "RESTART", restartAudio, 78, 30);
		addButton(margin + 94, playerY + 9, "-5 SEC", function() seekAudio(-5000, true), 70, 30);
		playButton = addButton(margin + 170, playerY + 9, "PLAY", togglePlayback, 82, 30);
		addButton(margin + 258, playerY + 9, "+5 SEC", function() seekAudio(5000, true), 70, 30);
		currentTimeText = addLabel(margin + 340, playerY + 13, 100, "00:00.000", 13, FlxColor.WHITE, LEFT);
		durationText = addLabel(screenW - margin - 112, playerY + 13, 100, "00:00.000", 13, 0xFFB9C7D5, RIGHT);

		var progressY = playerY + 49;
		var progressBg = new FlxSprite(margin + 12, progressY).makeGraphic(1, 5, 0xFF586574);
		progressWidth = fullW - 24;
		progressBg.setGraphicSize(progressWidth, 5);
		progressBg.updateHitbox();
		add(progressBg);
		progressFill = new FlxSprite(margin + 12, progressY).makeGraphic(1, 5, 0xFF69A8F5);
		progressFill.setGraphicSize(1, 5);
		progressFill.updateHitbox();
		add(progressFill);

		style = LyricsVisualStyle.getGlobal();
		refreshControls();
		refreshAvailableFonts();
		lastSavedStyleSnapshot = getStyleSnapshot();
	}

	function addPanel(x:Float, y:Float, width:Int, height:Int, color:FlxColor):FlxSprite
	{
		var panel = new FlxSprite(x, y).makeGraphic(width, height, FlxColor.TRANSPARENT);
		FlxSpriteUtil.drawRoundRect(panel, 0, 0, width, height, 12, 12, color);
		panel.updateHitbox();
		panel.scrollFactor.set();
		add(panel);
		return panel;
	}

	function addLabel(x:Float, y:Float, width:Float, value:String, size:Int, color:FlxColor, alignment:Dynamic):FlxText
	{
		var label = new FlxText(x, y, width, value, size);
		label.setFormat(Paths.font("vcr.ttf"), size, color, alignment);
		label.antialiasing = true;
		label.scrollFactor.set();
		add(label);
		return label;
	}

	function addButton(x:Float, y:Float, label:String, callback:Void->Void, width:Int, height:Int):PsychUIButton
	{
		var button = new PsychUIButton(x, y, label, callback, width, height);
		button.bg.makeGraphic(width, height, FlxColor.TRANSPARENT);
		FlxSpriteUtil.drawRoundRect(button.bg, 0, 0, width, height, 7, 7, FlxColor.WHITE);
		// PsychUIButton.resize() initially scales its 1x1 background to the
		// requested dimensions. After replacing that graphic with a full-size
		// bitmap, reset the scale or both rendering and touch bounds multiply.
		button.bg.scale.set(1, 1);
		button.bg.updateHitbox();
		button.normalStyle.bgColor = 0xFF344252;
		button.normalStyle.textColor = FlxColor.WHITE;
		button.normalStyle.bgAlpha = 0.96;
		button.hoverStyle.bgColor = 0xFF547495;
		button.hoverStyle.textColor = FlxColor.WHITE;
		button.hoverStyle.bgAlpha = 1;
		button.clickStyle.bgColor = 0xFF3C719D;
		button.clickStyle.textColor = FlxColor.WHITE;
		button.clickStyle.bgAlpha = 1;
		button.text.setFormat(Paths.font("vcr.ttf"), 12, FlxColor.WHITE, CENTER);
		button.text.antialiasing = true;
		button.scrollFactor.set();
		add(button);
		return button;
	}

	function loadAvailableMods():Void
	{
		mods = [];
		try
		{
			for (folder in Mods.getModDirectories())
			{
				if (NativeFileSystem.isDirectory("mods/" + folder + "/songs"))
					mods.push(folder);
			}
		}
		catch (e:Dynamic)
		{
			setStatus("Could not list mod folders: " + Std.string(e));
		}

		mods.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));
		if (mods.length == 0)
		{
			selectedMod = "";
			modNameText.text = "No mods found";
			songNameText.text = "No song";
			setStatus("Install a mod containing songs/.");
			refreshControls();
			return;
		}

		modIndex = mods.indexOf(previousModDirectory);
		if (modIndex < 0) modIndex = 0;
		updateSelectedMod();
	}

	function changeMod(change:Int):Void
	{
		if (mods.length == 0) return;
		modIndex = (modIndex + change) % mods.length;
		if (modIndex < 0) modIndex += mods.length;
		updateSelectedMod();
	}

	function updateSelectedMod():Void
	{
		loadedLyricsPath = null;
		selectedMod = mods[modIndex];
		Mods.currentModDirectory = selectedMod;
		modNameText.text = selectedMod;
		songs = [];
		var songRoot = "mods/" + selectedMod + "/songs";
		try
		{
			for (folder in NativeFileSystem.readDirectory(songRoot))
			{
				var normalized = Paths.formatToSongPath(folder);
				var folderPath = songRoot + "/" + normalized;
				var instPath = folderPath + "/Inst." + Paths.SOUND_EXT;
				if (NativeFileSystem.isDirectory(folderPath) && NativeFileSystem.exists(instPath) && !songs.contains(normalized))
					songs.push(normalized);
			}
		}
		catch (e:Dynamic)
		{
			setStatus("Could not read this mod's song folders: " + Std.string(e));
		}

		songs.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));
		songIndex = 0;
		selectedSong = "";
		songNameText.text = songs.length > 0 ? songs[0] : "No songs found";
		style = LyricsVisualStyle.getGlobal();
		lastSavedStyleSnapshot = getStyleSnapshot();
		refreshAvailableFonts();
		stopAudio();
		clearPreview();
		setStatus(songs.length > 0 ? "Choose a song and press RELOAD." : "This mod has no instrumental folders.");
		refreshControls();
	}

	function changeSong(change:Int):Void
	{
		if (songs.length == 0) return;
		loadedLyricsPath = null;
		songIndex = (songIndex + change) % songs.length;
		if (songIndex < 0) songIndex += songs.length;
		songNameText.text = songs[songIndex];
		selectedSong = "";
		stopAudio();
		clearPreview();
		setStatus("Song changed. Press RELOAD to load its lyrics and instrumental.");
	}

	function reloadSong():Void
	{
		if (selectedMod.length == 0 || songs.length == 0)
		{
			setStatus("Select a mod and a song first.");
			return;
		}

		selectedSong = songs[songIndex];
		songNameText.text = selectedSong;
		Mods.currentModDirectory = selectedMod;
		loadedLyricsPath = null;
		stopAudio();
		clearPreview();

		var fileName = getLyricsFileName();
		var songFolder = Paths.formatToSongPath(selectedSong);
		var lyricsPath = "mods/" + selectedMod + "/data/" + songFolder + "/" + fileName;
		// Keep the chart-style legacy lyric filename inside this song's folder.
		if (!NativeFileSystem.exists(lyricsPath) && selectedFileType == "lyrics")
		{
			var legacyPath = "mods/" + selectedMod + "/data/" + songFolder + "/lyrics.json";
			if (NativeFileSystem.exists(legacyPath)) lyricsPath = legacyPath;
		}
		if (!NativeFileSystem.exists(lyricsPath))
		{
			setStatus("No " + fileName + " found in this mod's data/" + songFolder + " folder.");
			return;
		}

		var fileContent:String = null;
		var loaded:Dynamic = null;
		try
		{
			fileContent = NativeFileSystem.getContent(lyricsPath);
			loaded = LyricsDisplay.readEntries(fileContent, selectedSong);
		}
		catch (e:Dynamic)
		{
			setStatus("Could not read the lyrics file: " + Std.string(e));
			return;
		}
		if (loaded == null || loaded.length == 0)
		{
			setStatus(fileName + " is invalid or its song field does not match the selected song.");
			return;
		}

		loadedLyricsPath = lyricsPath;
		style = LyricsVisualStyle.fromJson(fileContent, LyricsVisualStyle.getGlobal());
		lastSavedStyleSnapshot = getStyleSnapshot();
		refreshControls();

		try
		{
			audioPreview = new LyricsAudioPreview();
			if (!audioPreview.load(selectedSong, selectedMod))
			{
				setStatus("The engine could not load this instrumental.");
				return;
			}
			audio = audioPreview.instrumental;
			audioLength = audioPreview.length;
			audio.time = 0;
			audioPlaying = false;
			refreshAudioButtons();


			previewDisplay = LyricsDisplay.createPreview(loaded, FlxG.camera, style);
			if (previewDisplay != null)
			{
				var margin = 22;
				var previewY = 124;
				var previewH = Std.int(FlxG.height * 0.30);
				previewDisplay.setPreviewBounds(margin + 10, previewY + 28, FlxG.width - margin * 2 - 20, previewH - 38);
				add(previewDisplay);
				previewMessage.visible = false;
			}
			else
				previewMessage.visible = true;

			setStatus("Preview ready from " + fileName + ". Audio tracks: " + (audioPreview.voiceLabels.length > 0 ? audioPreview.voiceLabels.join(" / ") : "instrumental only"));
		}
		catch (e:Dynamic)
		{
			stopAudio();
			clearPreview();
			setStatus("Error loading this song: " + Std.string(e));
			return;
		}

		refreshPlaybackUi();
	}

	function getLyricsFileName():String
	{
		return selectedFileType + "-" + Paths.formatToSongPath(selectedSong) + ".json";
	}

	function toggleFileType():Void
	{
		selectedFileType = selectedFileType == "lyrics" ? "subtitles" : "lyrics";
		if (fileTypeButton != null)
			fileTypeButton.label = selectedFileType == "lyrics" ? "TYPE: LYRICS" : "TYPE: SUBTITLES";
		if (selectedSong.length > 0)
			reloadSong();
		else
			setStatus("Selected " + selectedFileType + " preview type.");
	}

	function clearPreview():Void
	{
		if (previewDisplay != null)
		{
			remove(previewDisplay, true);
			previewDisplay.destroy();
			previewDisplay = null;
		}
		if (previewMessage != null) previewMessage.visible = true;
	}


	function getStyleSnapshot():String
	{
		if (style == null) return "";
		var fields = Reflect.fields(style);
		fields.sort(function(a:String, b:String) return a < b ? -1 : (a > b ? 1 : 0));
		var values:Array<String> = [];
		for (field in fields) values.push(field + "=" + Std.string(Reflect.field(style, field)));
		return values.join("|");
	}

	function hasUnsavedStyleChanges():Bool
	{
		return getStyleSnapshot() != lastSavedStyleSnapshot;
	}

	function showSaveToast(title:String, detail:String = ""):Void
	{
		if (toastPanel == null)
		{
			var toastWidth:Int = 270;
			var toastHeight:Int = 44;
			var toastX:Float = (FlxG.width - toastWidth) * 0.5;
			toastTargetY = FlxG.height - toastHeight - 24;
			toastPanel = new FlxSprite(toastX, toastTargetY + 12).makeGraphic(toastWidth, toastHeight, FlxColor.TRANSPARENT);
			FlxSpriteUtil.drawRoundRect(toastPanel, 0, 0, toastWidth, toastHeight, 12, 12, 0xEE202A35);
			toastPanel.scrollFactor.set();
			toastPanel.alpha = 0;
			add(toastPanel);

			toastTitle = new FlxText(toastX + 10, toastTargetY + 6, toastWidth - 20, "", 13);
			toastTitle.setFormat(Paths.font("vcr.ttf"), 13, FlxColor.WHITE, CENTER);
			toastTitle.antialiasing = true;
			toastTitle.scrollFactor.set();
			toastTitle.alpha = 0;
			add(toastTitle);

			toastDetail = new FlxText(toastX + 10, toastTargetY + 31, toastWidth - 20, "", 9);
			toastDetail.setFormat(Paths.font("vcr.ttf"), 9, 0xFFB9C7D5, CENTER);
			toastDetail.antialiasing = true;
			toastDetail.scrollFactor.set();
			toastDetail.alpha = 0;
			add(toastDetail);
		}
		toastTitle.text = title;
		toastDetail.text = detail;
		toastDetail.visible = detail != null && detail.length > 0;
		if (toastDetail.visible) toastTitle.y = toastTargetY + 6;
		else toastTitle.y = toastTargetY + (toastPanel.height - toastTitle.height) * 0.5;
		toastAge = 0;
		toastPanel.visible = true;
		toastTitle.visible = true;
		toastDetail.visible = detail != null && detail.length > 0;
		toastPanel.alpha = 1;
		toastTitle.alpha = 1;
		toastDetail.alpha = toastDetail.visible ? 1 : 0;
		toastPanel.y = toastTargetY + 12;
		toastTitle.y += 12;
		toastDetail.y = toastTargetY + 31 + 12;
	}

	function updateSaveToast(elapsed:Float):Void
	{
		if (toastPanel == null || !toastPanel.visible) return;
		toastAge += elapsed;
		var enter:Float = FlxMath.bound(toastAge / 0.16, 0, 1);
		var fade:Float = toastAge > 1.65 ? FlxMath.bound((2.0 - toastAge) / 0.35, 0, 1) : 1;
		var offset:Float = 12 * (1 - enter);
		toastPanel.y = toastTargetY + offset;
		toastTitle.y = toastTargetY + (toastDetail.visible ? 6 : (toastPanel.height - toastTitle.height) * 0.5) + offset;
		toastDetail.y = toastTargetY + 31 + offset;
		toastPanel.alpha = fade;
		toastTitle.alpha = fade;
		toastDetail.alpha = fade;
		if (toastAge >= 2.0)
		{
			toastPanel.visible = false;
			toastTitle.visible = false;
			toastDetail.visible = false;
		}
	}

	function changeStyle(mutator:Void->Void):Void
	{
		if (style == null) style = new LyricsVisualStyle();
		mutator();
		LyricsVisualStyle.setForMod(selectedMod, style);
		if (previewDisplay != null)
			previewDisplay.setStyle(style);
		refreshControls();
		setStatus("Preview updated. SAVE THEME IN FILE stores it in this JSON; SAVE CHANGES stores it globally.");
	}

	function resetStyle():Void
	{
		style = LyricsVisualStyle.resetForMod(selectedMod);
		if (previewDisplay != null)
			previewDisplay.setStyle(style);
		refreshControls();
		setStatus("Preview reset. Save it in this JSON or globally using the corresponding button.");
	}

	function cycleTextColor():Void
	{
		changeStyle(function()
		{
			var index = TEXT_COLORS.indexOf(style.textColor);
			style.textColor = TEXT_COLORS[(index + 1) % TEXT_COLORS.length];
		});
	}

	function cycleOutlineColor():Void
	{
		changeStyle(function()
		{
			var index = OUTLINE_COLORS.indexOf(style.outlineColor);
			style.outlineColor = OUTLINE_COLORS[(index + 1) % OUTLINE_COLORS.length];
		});
	}

	function adjustSize(change:Int):Void
		changeStyle(function() style.fontSize = Std.int(FlxMath.bound(style.fontSize + change, 16, 64)));

	function adjustOutline(change:Float):Void
		changeStyle(function() style.outlineSize = FlxMath.bound(style.outlineSize + change, 0, 8));

	function adjustTextOpacity(change:Float):Void
	{
		changeStyle(function() style.textOpacity = FlxMath.bound(style.textOpacity + change, 0, 1));
	}

	function toggleBackground():Void
	{
		changeStyle(function() style.backgroundEnabled = !style.backgroundEnabled);
	}

	function cycleBackgroundColor():Void
	{
		changeStyle(function()
		{
			var index = BACKGROUND_COLORS.indexOf(style.backgroundColor);
			style.backgroundColor = BACKGROUND_COLORS[(index + 1) % BACKGROUND_COLORS.length];
		});
	}

	function adjustBackgroundOpacity(change:Float):Void
	{
		changeStyle(function() style.backgroundOpacity = FlxMath.bound(style.backgroundOpacity + change, 0, 1));
	}

	function cycleAlignment():Void
	{
		changeStyle(function()
		{
			var index = ALIGNMENTS.indexOf(style.horizontalAlign);
			style.horizontalAlign = ALIGNMENTS[(index + 1) % ALIGNMENTS.length];
		});
	}

	function cycleVertical():Void
	{
		changeStyle(function()
		{
			var index = VERTICAL_POSITIONS.indexOf(style.verticalAlign);
			style.verticalAlign = VERTICAL_POSITIONS[(index + 1) % VERTICAL_POSITIONS.length];
		});
	}

	function adjustOffset(horizontal:Bool, change:Float):Void
	{
		changeStyle(function()
		{
			if (horizontal)
				style.offsetX = FlxMath.bound(style.offsetX + change, -FlxG.width * 0.4, FlxG.width * 0.4);
			else
				style.offsetY = FlxMath.bound(style.offsetY + change, -FlxG.height * 0.35, FlxG.height * 0.35);
		});
	}

	function cycleInAnimation():Void
	{
		changeStyle(function()
		{
			var index = IN_ANIMATIONS.indexOf(style.inAnimation);
			style.inAnimation = IN_ANIMATIONS[(index + 1) % IN_ANIMATIONS.length];
		});
	}

	function cycleOutAnimation():Void
	{
		changeStyle(function()
		{
			var index = OUT_ANIMATIONS.indexOf(style.outAnimation);
			style.outAnimation = OUT_ANIMATIONS[(index + 1) % OUT_ANIMATIONS.length];
		});
	}

	function adjustDuration(isIn:Bool, change:Float):Void
	{
		changeStyle(function()
		{
			if (isIn)
				style.inDuration = FlxMath.bound(style.inDuration + change, 0.05, 1.50);
			else
				style.outDuration = FlxMath.bound(style.outDuration + change, 0.05, 1.50);
		});
	}

	function refreshControls():Void
	{
		if (style == null || textColorButton == null) return;
		var textIndex = TEXT_COLORS.indexOf(style.textColor);
		var edgeIndex = OUTLINE_COLORS.indexOf(style.outlineColor);
		if (textIndex < 0) textIndex = 0;
		if (edgeIndex < 0) edgeIndex = 0;

		textColorButton.label = "TEXT: " + TEXT_COLOR_NAMES[textIndex];
		outlineColorButton.label = "EDGE: " + OUTLINE_COLOR_NAMES[edgeIndex];
		sizeMinusButton.label = "SIZE -";
		sizePlusButton.label = "SIZE +";
		outlineMinusButton.label = "EDGE -";
		outlinePlusButton.label = "EDGE +";
		alignmentButton.label = "ALIGN: " + style.horizontalAlign;
		verticalButton.label = "VERT: " + style.verticalAlign;
		inAnimationButton.label = "IN: " + style.inAnimation;
		outAnimationButton.label = "OUT: " + style.outAnimation;
		inDurationMinusButton.label = "IN -";
		inDurationPlusButton.label = "IN +";
		outDurationMinusButton.label = "OUT -";
		outDurationPlusButton.label = "OUT +";
		if (fontButton != null) fontButton.label = "FONT: " + (style.fontFile == null || style.fontFile.length == 0 ? "VCR" : style.fontFile.substr(style.fontFile.lastIndexOf("/") + 1));
		if (textOpacityValueText != null) textOpacityValueText.text = "TEXT " + Std.int(Math.round(style.textOpacity * 100)) + "%";
		if (textOpacityMinusButton != null) textOpacityMinusButton.label = "-";
		if (textOpacityPlusButton != null) textOpacityPlusButton.label = "+";
		if (backgroundToggleButton != null) backgroundToggleButton.label = style.backgroundEnabled ? "BG: ON" : "BG: OFF";
		if (backgroundColorButton != null)
		{
			var bgIndex = BACKGROUND_COLORS.indexOf(style.backgroundColor);
			if (bgIndex < 0) bgIndex = 0;
			backgroundColorButton.label = "BG: " + BACKGROUND_COLOR_NAMES[bgIndex];
		}
		if (backgroundOpacityValueText != null) backgroundOpacityValueText.text = "BG " + Std.int(Math.round(style.backgroundOpacity * 100)) + "%";
		if (backgroundOpacityMinusButton != null) backgroundOpacityMinusButton.label = "-";
		if (backgroundOpacityPlusButton != null) backgroundOpacityPlusButton.label = "+";
	}

	function refreshAvailableFonts():Void
	{
		availableFonts = [];
		try
		{
			var fontDirectories:Array<String> = ["mods/fonts"];
			for (folder in Mods.getModDirectories()) fontDirectories.push("mods/" + folder + "/fonts");
			for (fontDir in fontDirectories)
			{
				if (!NativeFileSystem.isDirectory(fontDir)) continue;
				for (file in NativeFileSystem.readDirectory(fontDir))
				{
					var lower = file.toLowerCase();
					if (lower.endsWith(".ttf") || lower.endsWith(".otf"))
					{
						var fullPath = fontDir + "/" + file;
						if (NativeFileSystem.exists(fullPath) && !availableFonts.contains(fullPath)) availableFonts.push(fullPath);
					}
				}
			}
		}
		catch (e:Dynamic) trace("Could not scan mod fonts: " + Std.string(e));
		availableFonts.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));
		if (style != null && style.fontFile != null && style.fontFile.length > 0 && !NativeFileSystem.exists(style.fontFile)) style.fontFile = "";
		refreshControls();
	}

	function cycleFont():Void
	{
		if (availableFonts.length == 0)
		{
			style.fontFile = "";
			if (previewDisplay != null) previewDisplay.setStyle(style);
			refreshControls();
			setStatus("No mod fonts found. The built-in VCR font will be used.");
			return;
		}
		var index = availableFonts.indexOf(style.fontFile);
		style.fontFile = index >= availableFonts.length - 1 ? "" : availableFonts[index + 1];
		if (previewDisplay != null) previewDisplay.setStyle(style);
		refreshControls();
		setStatus("Font preview updated. Save it in this JSON or globally using the corresponding button.");
	}

	function saveThemeInFile():Bool
	{
		if (style == null || selectedMod.length == 0 || selectedSong.length == 0 || loadedLyricsPath == null)
		{
			setStatus("Load a valid lyrics JSON file before saving its theme.");
			return false;
		}

		#if sys
		try
		{
			var resolvedPath = NativeFileSystem.getPathLike(loadedLyricsPath);
			if (resolvedPath == null)
			{
				setStatus("The original JSON file is no longer available at its mod path.");
				return false;
			}

			var originalJson = sys.io.File.getContent(resolvedPath);
			if (LyricsDisplay.readEntries(originalJson, selectedSong) == null)
			{
				setStatus("The original JSON is invalid or no longer matches this song. Nothing was changed.");
				return false;
			}

			var document:Dynamic = Json.parse(originalJson);
			var documentSong:Dynamic = Reflect.field(document, "song");
			var documentLyrics:Dynamic = Reflect.field(document, "lyrics");
			if (!Std.isOfType(documentSong, String)
				|| Paths.formatToSongPath(Std.string(documentSong)) != Paths.formatToSongPath(selectedSong)
				|| !Std.isOfType(documentLyrics, Array))
			{
				setStatus("The JSON structure changed. Nothing was written.");
				return false;
			}

			// Keep every root field and lyric entry, but normalize the visible JSON order.
			// "song" stays immediately after "lyrics" instead of drifting below visualStyle.
			Reflect.setField(document, "visualStyle", style.toDynamic());
			var orderedDocument:Dynamic = {};
			Reflect.setField(orderedDocument, "lyrics", Reflect.field(document, "lyrics"));
			Reflect.setField(orderedDocument, "song", documentSong);
			var orderedFields:Array<String> = ["lyrics", "song", "visualStyle", "type", "author"];
			for (field in orderedFields)
			{
				if (field == "lyrics" || field == "song" || !Reflect.hasField(document, field)) continue;
				Reflect.setField(orderedDocument, field, Reflect.field(document, field));
			}
			for (field in Reflect.fields(document))
			{
				if (orderedFields.indexOf(field) >= 0) continue;
				Reflect.setField(orderedDocument, field, Reflect.field(document, field));
			}
			var updatedJson = Json.stringify(orderedDocument, null, "  ");

			// Validate the complete output before touching the original file.
			var checkDocument:Dynamic = Json.parse(updatedJson);
			if (!Reflect.hasField(checkDocument, "visualStyle")
				|| LyricsDisplay.readEntries(updatedJson, selectedSong) == null)
			{
				setStatus("The updated JSON did not pass validation. Nothing was written.");
				return false;
			}

			// This writes back to the same resolved path; it does not create another JSON.
			if (!NativeFileSystem.saveContent(loadedLyricsPath, updatedJson))
			{
				setStatus("Could not write or verify the existing JSON file. Check mod-folder access.");
				return false;
			}

			var savedJson = NativeFileSystem.getContent(loadedLyricsPath);
			if (savedJson != updatedJson || LyricsDisplay.readEntries(savedJson, selectedSong) == null)
			{
				setStatus("The file write could not be verified. Please check the original JSON.");
				return false;
			}

			lastSavedStyleSnapshot = getStyleSnapshot();
			showSaveToast("THEME SAVED IN JSON");
			setStatus("Theme saved in the existing file: " + loadedLyricsPath);
			return true;
		}
		catch (e:Dynamic)
		{
			trace("Lyrics theme could not be saved into its JSON: " + Std.string(e));
			setStatus("Could not update the existing JSON: " + Std.string(e));
			return false;
		}
		#else
		setStatus("Saving a theme into a mod JSON requires native file-system access.");
		return false;
		#end
	}

	function saveChanges():Bool
	{
		if (style.fontFile != null && style.fontFile.length > 0 && !NativeFileSystem.exists(style.fontFile)) style.fontFile = "";
		if (LyricsVisualStyle.saveGlobal(style))
		{
			lastSavedStyleSnapshot = getStyleSnapshot();
			showSaveToast("CHANGES SAVED");
			return true;
		}
		setStatus("Could not save the global style. Your preview remains available in this editor.");
		return false;
	}

	function restartAudio():Void
	{
		if (audioPreview == null || audio == null) return;
		audioPreview.restart();
		audioPlaying = audioPreview.isPlaying;
		if (previewDisplay != null) previewDisplay.setPreviewTime(0);
		refreshPlaybackUi();
	}

	function togglePlayback():Void
	{
		if (audio == null)
		{
			setStatus("Load a song with lyrics first.");
			return;
		}
		if (audioPlaying)
		{
			audioPreview.pause();
			audioPlaying = false;
		}
		else
		{
			audioPreview.play();
			audioPlaying = true;
		}
		refreshPlaybackUi();
	}

	function seekAudio(delta:Float, resume:Bool):Void
	{
		if (audio == null) return;
		var shouldResume = resume && audioPlaying;
		if (audioPreview != null) audioPreview.pause();
		audioPreview.seek(FlxMath.bound(audio.time + delta, 0, audio.length));
		if (shouldResume)
			audioPreview.play();
		else
			audioPlaying = false;
		if (previewDisplay != null)
			previewDisplay.setPreviewTime(audio.time);
		refreshPlaybackUi();
	}

	function stopAudio():Void
	{
		audioPlaying = false;
		if (audioPreview != null)
		{
			audioPreview.stop();
			audioPreview = null;
		}
		audio = null;
		audioLength = 0;
		refreshAudioButtons();
		refreshPlaybackUi();
	}

	function refreshAudioButtons():Void
	{
		var count = audioPreview != null ? audioPreview.voices.length : 0;
		if (instToggle != null) instToggle.label = audioPreview != null && audioPreview.instEnabled ? "INST ✓" : "INST ○";
		if (voiceToggle != null)
		{
			voiceToggle.visible = count > 0;
			voiceToggle.label = count > 0 ? (audioPreview.voiceEnabled[0] ? "V1 ✓" : "V1 ○") : "V1";
		}
		if (voice2Toggle != null)
		{
			voice2Toggle.visible = count > 1;
			voice2Toggle.label = count > 1 ? (audioPreview.voiceEnabled[1] ? "V2 ✓" : "V2 ○") : "V2";
		}
	}

	function toggleInstAudio():Void
	{
		if (audioPreview == null) return;
		audioPreview.setInstEnabled(!audioPreview.instEnabled);
		refreshAudioButtons();
	}

	function toggleVoiceAudio(index:Int):Void
	{
		if (audioPreview == null || index >= audioPreview.voices.length) return;
		audioPreview.setVoiceEnabled(index, !audioPreview.voiceEnabled[index]);
		refreshAudioButtons();
	}

	function refreshPlaybackUi():Void
	{
		if (currentTimeText == null) return;

		var time = audio != null ? Std.int(Math.max(0, Math.round(audio.time))) : 0;
		if (time != lastDisplayedAudioTime)
		{
			currentTimeText.text = formatTime(time);
			lastDisplayedAudioTime = time;
		}

		var duration = Std.int(Math.max(0, Math.round(audioLength)));
		if (duration != lastDisplayedAudioLength)
		{
			durationText.text = formatTime(duration);
			lastDisplayedAudioLength = duration;
		}

		var playLabel = audioPlaying ? "PAUSE" : "PLAY";
		if (playButton != null && playButton.label != playLabel) playButton.label = playLabel;

		var percent:Float = audio != null && audioLength > 0 ? FlxMath.bound(audio.time / audioLength, 0, 1) : 0;
		var fillWidth = Std.int(Math.max(1, progressWidth * percent));
		if (fillWidth != lastRenderedProgressWidth)
		{
			progressFill.setGraphicSize(fillWidth, 5);
			progressFill.updateHitbox();
			lastRenderedProgressWidth = fillWidth;
		}
	}

	function formatTime(milliseconds:Float):String
	{
		var total = Std.int(Math.max(0, Math.round(milliseconds)));
		var minutes = Std.int(total / 60000);
		var seconds = Std.int((total % 60000) / 1000);
		var millis = total % 1000;
		return StringTools.lpad(Std.string(minutes), "0", 2) + ":" + StringTools.lpad(Std.string(seconds), "0", 2) + "." +
			StringTools.lpad(Std.string(millis), "0", 3);
	}

	function setStatus(value:String):Void
	{
		if (statusText != null) statusText.text = value;
	}

	override public function update(elapsed:Float):Void
	{
		if (previewDisplay != null && audio != null) previewDisplay.setPreviewTime(audio.time);
		super.update(elapsed);
		updateSaveToast(elapsed);
		if (audioPreview != null) audioPreview.updateSync();
		if (audio != null)
		{
			audioPlaying = audioPreview != null && audioPreview.isPlaying;
			refreshPlaybackUi();
		}

		if (!exitPromptOpen && controls.BACK)
			onBack();
	}


	function addExitPromptTouchBlocker(x:Float, y:Float, width:Int, height:Int):Void
	{
		if (width <= 0 || height <= 0) return;
		var blocker = new PsychUIButton(x, y, "", function() {}, width, height);
		blocker.bg.alpha = 0;
		blocker.text.alpha = 0;
		blocker.normalStyle.bgAlpha = 0;
		blocker.hoverStyle.bgAlpha = 0;
		blocker.clickStyle.bgAlpha = 0;
		blocker.broadcastButtonEvent = false;
		blocker.scrollFactor.set();
		add(blocker);
		exitPromptTouchBlockers.push(blocker);
	}

	function openExitPrompt():Void
	{
		if (exitPromptOpen) return;
		exitPromptOpen = true;
		exitPromptBlocked = [];
		for (member in members)
		{
			if (member != null)
			{
				exitPromptBlocked.push({target: member, wasActive: member.active});
				member.active = false;
			}
		}

		var panelW:Int = Std.int(Math.min(460, FlxG.width - 28));
		var panelH:Int = 166;
		var panelX:Float = (FlxG.width - panelW) * 0.5;
		var panelY:Float = (FlxG.height - panelH) * 0.5;

		exitPromptOverlay = new FlxSprite().makeGraphic(1, 1, 0x99000000);
		exitPromptOverlay.setGraphicSize(FlxG.width, FlxG.height);
		exitPromptOverlay.updateHitbox();
		exitPromptOverlay.scrollFactor.set();
		add(exitPromptOverlay);

		// These invisible buttons consume taps everywhere outside/inside the
		// dialog's empty areas. The real dialog buttons are added afterwards,
		// so they retain priority and remain usable.
		exitPromptTouchBlockers = [];
		addExitPromptTouchBlocker(0, 0, FlxG.width, Std.int(panelY));
		addExitPromptTouchBlocker(0, panelY + panelH, FlxG.width, Std.int(FlxG.height - panelY - panelH));
		addExitPromptTouchBlocker(0, panelY, Std.int(panelX), panelH);
		addExitPromptTouchBlocker(panelX + panelW, panelY, Std.int(FlxG.width - panelX - panelW), panelH);
		addExitPromptTouchBlocker(panelX, panelY, panelW, panelH);

		// No panel background: keep the prompt text floating over the dimmed screen.

		exitPromptTitle = new FlxText(panelX + 12, panelY + 16, panelW - 24, "ARE YOU SURE YOU WANT TO EXIT?", 17);
		exitPromptTitle.setFormat(Paths.font("vcr.ttf"), 17, FlxColor.WHITE, CENTER);
		exitPromptTitle.antialiasing = true;
		exitPromptTitle.scrollFactor.set();
		add(exitPromptTitle);

		exitPromptDetail = new FlxText(panelX + 14, panelY + 53, panelW - 28, "You haven't saved your changes yet.", 12);
		exitPromptDetail.setFormat(Paths.font("vcr.ttf"), 12, FlxColor.WHITE, CENTER);
		exitPromptDetail.antialiasing = true;
		exitPromptDetail.scrollFactor.set();
		add(exitPromptDetail);

		var buttonW:Int = Std.int((panelW - 42) / 2);
		var buttonY:Float = panelY + 104;
		exitPromptKeepButton = addButton(panelX + 14, buttonY, "SAVE & EXIT", function()
		{
			if (saveChanges()) finishExit();
		}, buttonW, 42);
		exitPromptKeepButton.text.setFormat(Paths.font("vcr.ttf"), 10, FlxColor.BLACK, CENTER);
		exitPromptKeepButton.normalStyle.bgColor = FlxColor.WHITE;
		exitPromptKeepButton.normalStyle.textColor = FlxColor.BLACK;
		exitPromptKeepButton.hoverStyle.bgColor = 0xFFE4E8EC;
		exitPromptKeepButton.hoverStyle.textColor = FlxColor.BLACK;
		exitPromptKeepButton.clickStyle.bgColor = 0xFFCDD4DB;
		exitPromptKeepButton.clickStyle.textColor = FlxColor.BLACK;

		exitPromptExitButton = addButton(panelX + panelW - buttonW - 14, buttonY, "EXIT", function()
		{
			finishExit();
		}, buttonW, 42);
		exitPromptExitButton.text.setFormat(Paths.font("vcr.ttf"), 12, FlxColor.WHITE, CENTER);
		exitPromptExitButton.normalStyle.bgColor = 0xFFD94343;
		exitPromptExitButton.normalStyle.textColor = FlxColor.WHITE;
		exitPromptExitButton.hoverStyle.bgColor = 0xFFB92F2F;
		exitPromptExitButton.hoverStyle.textColor = FlxColor.WHITE;
		exitPromptExitButton.clickStyle.bgColor = 0xFF8F2020;
		exitPromptExitButton.clickStyle.textColor = FlxColor.WHITE;
	}

	function closeExitPrompt():Void
	{
		exitPromptOpen = false;
		for (blocked in exitPromptBlocked)
			if (blocked != null && blocked.target != null) blocked.target.active = blocked.wasActive;
		exitPromptBlocked = [];
		for (blocker in exitPromptTouchBlockers)
			if (blocker != null) { remove(blocker, true); blocker.destroy(); }
		exitPromptTouchBlockers = [];
		if (exitPromptOverlay != null) { remove(exitPromptOverlay, true); exitPromptOverlay.destroy(); }
		if (exitPromptPanel != null) { remove(exitPromptPanel, true); exitPromptPanel.destroy(); }
		if (exitPromptTitle != null) { remove(exitPromptTitle, true); exitPromptTitle.destroy(); }
		if (exitPromptDetail != null) { remove(exitPromptDetail, true); exitPromptDetail.destroy(); }
		if (exitPromptKeepButton != null) { remove(exitPromptKeepButton, true); exitPromptKeepButton.destroy(); }
		if (exitPromptExitButton != null) { remove(exitPromptExitButton, true); exitPromptExitButton.destroy(); }
		exitPromptOverlay = null;
		exitPromptPanel = null;
		exitPromptTitle = null;
		exitPromptDetail = null;
		exitPromptKeepButton = null;
		exitPromptExitButton = null;
	}

	function finishExit():Void
	{
		closeExitPrompt();
		stopAudio();
		MusicBeatState.switchState(new MasterEditorMenu());
	}

	function onBack():Void
	{
		if (exitPromptOpen) return;
		if (hasUnsavedStyleChanges())
		{
			openExitPrompt();
			return;
		}
		finishExit();
	}

	override public function destroy():Void
	{
		stopAudio();
		if (previewDisplay != null)
		{
			remove(previewDisplay, true);
			previewDisplay.destroy();
			previewDisplay = null;
		}
		Mods.currentModDirectory = previousModDirectory;
		super.destroy();
	}
}
