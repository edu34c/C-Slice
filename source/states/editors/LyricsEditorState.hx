package states.editors;

import backend.Mods;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.sound.FlxSound;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import backend.Paths;
import backend.ui.PsychUIButton;
import backend.ui.PsychUISlider;
import backend.ui.PsychUIInputText;
import haxe.Json;
import mobile.backend.StorageUtil;
import mikolka.funkin.custom.NativeFileSystem;
import flash.media.Sound;
import StringTools;
import objects.LyricsAudioPreview;

typedef LyricsEditorEntry = {
	var time:Int;
	var text:String;
	var order:Int;
}

/**
 * Standalone tool for authoring per-song lyrics and subtitles JSON files.
 * It deliberately owns its audio player and does not modify ChartingState.
 */
class LyricsEditorState extends MusicBeatState
{
	static inline var VISIBLE_ROWS_MAX:Int = 8;
	static inline var LIST_Y:Float = 258;
	static inline var BOTTOM_PANEL_HEIGHT:Float = 176;
	static inline var SCROLLBAR_HIT_WIDTH:Int = 44;
	static inline var SCROLLBAR_TRACK_WIDTH:Int = 6;
	static inline var SCROLLBAR_THUMB_WIDTH:Int = 16;
	static inline var SCROLLBAR_THUMB_HEIGHT:Int = 48;

	var previousModDirectory:String = "";
	var selectedMod:String = "";
	var selectedSong:String = "";
	var selectedFileType:String = "lyrics";
	var mods:Array<String> = [];
	var songs:Array<String> = [];
	var modIndex:Int = 0;
	var songIndex:Int = 0;

	var entries:Array<LyricsEditorEntry> = [];
	var lastExportedSnapshot:String = "";
	var nextOrder:Int = 0;
	var editingIndex:Int = -1;
	var lineOffset:Int = 0;
	var visibleRowCount:Int = 6;

	var audio:FlxSound;
	var audioPlaying:Bool = false;
	var audioLength:Float = 0;
	var audioPreview:LyricsAudioPreview;
	var instToggle:PsychUIButton;
	var voiceToggle:PsychUIButton;
	var voice2Toggle:PsychUIButton;

	var modNameText:FlxText;
	var statusText:FlxText;
	var currentTimeText:FlxText;
	var durationText:FlxText;
	var progressFill:FlxSprite;
	var progressWidth:Int = 1;
	var lastDisplayedAudioTime:Int = -1;
	var lastDisplayedAudioLength:Int = -1;
	var lastRenderedProgressWidth:Int = -1;
	var playButton:PsychUIButton;

	var songInput:PsychUIInputText;
	var lyricInput:PsychUIInputText;
	var lyricInputSecond:PsychUIInputText;
	var authorInput:PsychUIInputText;
	var timeInput:PsychUIInputText;
	var lineButtons:Array<PsychUIButton> = [];
	var lineProgressFills:Array<FlxSprite> = [];
	var lineScrollBaseY:Array<Float> = [];
	var lineScrollAnimating:Bool = false;
	var lineScrollElapsed:Float = 0;
	var lineScrollDuration:Float = 0.24;
	var lineScrollStartOffset:Int = 0;
	var lineScrollTargetOffset:Int = 0;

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

	var listPreviousButton:PsychUIButton;
	var listNextButton:PsychUIButton;
	var fileTypeButton:PsychUIButton;
	var scrollStepSlider:PsychUISlider;
	var scrollAnimationButton:PsychUIButton;
	var scrollStep:Int = 1;
	var scrollAnimationEnabled:Bool = true;

	// Dedicated right-edge scrollbar. The hit area is wider than its artwork so
	// it remains easy to grab on touch screens without overlapping lyric rows.
	var lineScrollbarTrack:FlxSprite;
	var lineScrollbarThumb:FlxSprite;
	var lineScrollbarTrackX:Float = 0;
	var lineScrollbarTrackY:Float = 0;
	var lineScrollbarTrackHeight:Float = 0;
	var lineScrollbarHitLeft:Float = 0;
	var lineScrollbarHitRight:Float = 0;
	var lineScrollbarDragging:Bool = false;
	var lineScrollbarDragOffset:Float = 0;
	var manualScrollPauseUntilNextLine:Bool = false;
	var manualScrollPauseIndex:Int = -1;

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
		var screenW:Int = FlxG.width;
		var screenH:Int = FlxG.height;
		var margin:Int = 24;
		var fullW:Int = screenW - margin * 2;

		var bg = new FlxSprite().makeGraphic(1, 1, 0xFF111820);
		bg.setGraphicSize(screenW, screenH);
		bg.updateHitbox();
		bg.scrollFactor.set();
		add(bg);

		addPanel(margin, 150, fullW, 96, 0xCC202A35);
		addPanel(margin, Std.int(LIST_Y), fullW, Std.int(screenH - LIST_Y - BOTTOM_PANEL_HEIGHT - 8), 0xCC202A35);
		addPanel(margin, screenH - Std.int(BOTTOM_PANEL_HEIGHT), fullW, Std.int(BOTTOM_PANEL_HEIGHT - 12), 0xCC202A35);

		var title = addLabel(margin, 12, fullW - 130, "C-SLICE  /  LYRICS EDITOR", 25, FlxColor.WHITE, LEFT);
		title.borderSize = 1;

		addButton(screenW - 112, 12, "BACK", onBack, 88, 34);

		addLabel(margin, 52, 115, "MOD DIRECTORY", 14, 0xFFB9C7D5, LEFT);
		addButton(margin, 73, "< MOD", function() changeMod(-1), 76, 36);
		modNameText = addLabel(margin + 86, 78, 300, "No mod selected", 18, FlxColor.WHITE, LEFT);
		addButton(margin + 394, 73, "MOD >", function() changeMod(1), 76, 36);

		addLabel(margin, 112, 52, "SONG", 14, 0xFFB9C7D5, LEFT);
		addButton(margin + 58, 109, "<", function() changeSong(-1), 42, 36);
		songInput = makeInput(margin + 108, 113, Std.int(Math.max(120, fullW - 330)), "", 17);
		songInput.maxLength = 100;
		songInput.onChange = function(oldText:String, newText:String)
		{
			if (selectedSong.length > 0 && Paths.formatToSongPath(newText) != Paths.formatToSongPath(selectedSong))
				clearLoadedSong();
		};
		songInput.onPressEnter = function(_)
		{
			releaseInputFocus();
			reloadSong();
		};
		add(songInput);
		addButton(screenW - 218, 109, ">", function() changeSong(1), 42, 36);
		addButton(screenW - 166, 109, "RELOAD SONG", reloadSong, 142, 36);

		currentTimeText = addLabel(margin + 8, 157, fullW - 145, "00:00.000", 24, FlxColor.WHITE, CENTER);
		durationText = addLabel(screenW - margin - 130, 162, 112, "00:00.000", 15, 0xFFB9C7D5, RIGHT);

		var progressY:Float = 194;
		var progressBg = new FlxSprite(margin + 10, progressY).makeGraphic(1, 6, 0xFF586574);
		progressWidth = fullW - 20;
		progressBg.setGraphicSize(progressWidth, 6);
		progressBg.updateHitbox();
		add(progressBg);

		progressFill = new FlxSprite(margin + 10, progressY).makeGraphic(1, 6, 0xFF4CAF50);
		progressFill.setGraphicSize(1, 6);
		progressFill.updateHitbox();
		add(progressFill);

		var controlsY:Int = 209;
		var centerX:Int = Std.int(screenW / 2);
		addButton(centerX - 188, controlsY, "RESTART", restartAudio, 78, 30);
		addButton(centerX - 104, controlsY, "-5 SEC", function() seekAudio(-5000, true), 76, 30);
		playButton = addButton(centerX - 22, controlsY, "PLAY", togglePlayback, 88, 30);
		addButton(centerX + 72, controlsY, "+5 SEC", function() seekAudio(5000, true), 76, 30);
		instToggle = addButton(screenW - margin - 174, controlsY, "INST ✓", toggleInstAudio, 52, 30);
		voiceToggle = addButton(screenW - margin - 118, controlsY, "V1 ✓", function() toggleVoiceAudio(0), 52, 30);
		voice2Toggle = addButton(screenW - margin - 62, controlsY, "V2 ✓", function() toggleVoiceAudio(1), 52, 30);
		voiceToggle.visible = false;
		voice2Toggle.visible = false;

		var listTop:Int = Std.int(LIST_Y);
		var bottomTop:Int = screenH - Std.int(BOTTOM_PANEL_HEIGHT);
		var rowsSpace:Int = bottomTop - (listTop + 42) - 8;
		visibleRowCount = Std.int(FlxMath.bound(Math.floor(rowsSpace / 37), 2, VISIBLE_ROWS_MAX));

		addLabel(margin + 10, listTop + 7, 230, "LYRICS MAP", 16, FlxColor.WHITE, LEFT);
		statusText = addLabel(margin + 150, listTop + 9, 238, "Select a mod and song.", 12, 0xFFB9C7D5, LEFT);
		addLabel(margin + 390, listTop + 8, 76, "SCROLL STEP", 10, 0xFFB9C7D5, CENTER);
		scrollStepSlider = new PsychUISlider(margin + 466, listTop + 13, function(value:Float)
		{
			scrollStep = Std.int(FlxMath.bound(Math.round(value), 1, visibleRowCount));
			if (scrollStepSlider != null) scrollStepSlider.valueText.text = '${scrollStep}x';
		}, 1, 1, visibleRowCount, 74, 0xFFB9C7D5, FlxColor.WHITE);
		scrollStepSlider.decimals = 0;
		scrollStepSlider.minText.visible = false;
		scrollStepSlider.maxText.visible = false;
		scrollStepSlider.labelText.visible = false;
		scrollStepSlider.scrollFactor.set();
		add(scrollStepSlider);
		scrollStepSlider.valueText.text = "1x";
		scrollAnimationButton = addButton(margin + 542, listTop + 4, "SCROLL ANIM: ON", toggleScrollAnimation, 126, 26);
		scrollAnimationButton.text.setFormat(Paths.font("vcr.ttf"), 11, FlxColor.WHITE, CENTER);
		listPreviousButton = addButton(screenW - margin - 132, listTop + 4, "PREV", function() scrollLines(-scrollStep), 56, 26);
		listNextButton = addButton(screenW - margin - 68, listTop + 4, "NEXT", function() scrollLines(scrollStep), 56, 26);

		var rowY:Int = listTop + 38;
		// Leave a dedicated gutter at the panel's far-right edge for the scrollbar.
		// Lyric row hitboxes stop before this gutter, so dragging cannot select rows.
		var lineRowWidth:Int = Std.int(Math.max(120, fullW - 62));
		for (slot in 0...visibleRowCount)
		{
			var lineButton = addButton(margin + 10, rowY + slot * 37, "", function() selectVisibleLine(slot), lineRowWidth, 33);
			lineButton.visible = false;

			// Fixed-width green playhead. Keep it as a state sprite so its screen
			// position is independent from PsychUIButton's internal group offsets.
			var progressFill = new FlxSprite(0, 0).makeGraphic(8, 27, 0xFF70D68C);
			progressFill.alpha = 0.30;
			progressFill.visible = false;
			progressFill.scrollFactor.set();
			lineProgressFills.push(progressFill);
			lineButtons.push(lineButton);
			lineScrollBaseY.push(lineButton.y);
			add(progressFill);
		}

		// Fixed-size scrollbar artwork; only its position changes as the list moves.
		var listRight:Float = margin + fullW;
		lineScrollbarTrackY = rowY;
		lineScrollbarTrackHeight = (visibleRowCount - 1) * 37 + 33;
		lineScrollbarHitLeft = listRight - SCROLLBAR_HIT_WIDTH;
		lineScrollbarHitRight = listRight;
		lineScrollbarTrackX = listRight - 25;

		lineScrollbarTrack = new FlxSprite(lineScrollbarTrackX, lineScrollbarTrackY)
			.makeGraphic(SCROLLBAR_TRACK_WIDTH, Std.int(lineScrollbarTrackHeight), FlxColor.TRANSPARENT);
		FlxSpriteUtil.drawRoundRect(lineScrollbarTrack, 0, 0, SCROLLBAR_TRACK_WIDTH,
			Std.int(lineScrollbarTrackHeight), 3, 3, 0x66FFFFFF);
		lineScrollbarTrack.scrollFactor.set();
		lineScrollbarTrack.visible = false;
		add(lineScrollbarTrack);

		lineScrollbarThumb = new FlxSprite(lineScrollbarTrackX - 5, lineScrollbarTrackY)
			.makeGraphic(SCROLLBAR_THUMB_WIDTH, SCROLLBAR_THUMB_HEIGHT, FlxColor.TRANSPARENT);
		FlxSpriteUtil.drawRoundRect(lineScrollbarThumb, 0, 0, SCROLLBAR_THUMB_WIDTH,
			SCROLLBAR_THUMB_HEIGHT, 7, 7, FlxColor.WHITE);
		lineScrollbarThumb.alpha = 0.60;
		lineScrollbarThumb.scrollFactor.set();
		lineScrollbarThumb.visible = false;
		add(lineScrollbarThumb);

		var editorTop:Int = bottomTop;
		addLabel(margin + 8, editorTop + 2, fullW - 16, "LYRIC TEXT  (UP TO 2 LINES)", 13, 0xFFB9C7D5, LEFT);
		lyricInput = makeInput(margin + 8, editorTop + 24, fullW - 16, "", 17);
		lyricInput.maxLength = 250;
		lyricInput.onPressEnter = function(_)
		{
			releaseInputFocus();
			syncLine();
		};
		add(lyricInput);

		addLabel(margin + 8, editorTop + 54, 48, "LINE 2", 10, 0xFFB9C7D5, LEFT);
		lyricInputSecond = makeInput(margin + 58, editorTop + 51, fullW - 66, "", 17);
		lyricInputSecond.maxLength = 249;
		lyricInputSecond.onPressEnter = function(_)
		{
			releaseInputFocus();
			syncLine();
		};
		add(lyricInputSecond);

		addLabel(margin + 8, editorTop + 85, 112, "LYRICS AUTHOR", 12, 0xFFB9C7D5, LEFT);
		authorInput = makeInput(margin + 124, editorTop + 80, Std.int(Math.max(120, fullW - 132)), "Unknown", 15);
		authorInput.maxLength = 40;
		authorInput.onPressEnter = function(_)
		{
			releaseInputFocus();
		};
		add(authorInput);

		var actionY:Int = editorTop + 111;
		var x:Int = margin + 8;
		timeInput = makeInput(x, actionY + 2, 112, "00:00.000", 15);
		timeInput.maxLength = 16;
		timeInput.onPressEnter = function(_)
		{
			releaseInputFocus();
			applyManualLine();
		};
		add(timeInput);
		x += 120;

		addButton(x, actionY, "SYNC", syncLine, 92, 29);
		x += 98;
		addButton(x, actionY, "APPLY", applyManualLine, 88, 29);
		x += 94;
		addButton(x, actionY, "NEW", newLine, 66, 29);
		x += 72;
		addButton(x, actionY, "DELETE", deleteSelectedLine, 76, 29);
		x += 82;
		addButton(x, actionY, "EXPORT JSON", function() { exportLyrics(); }, 116, 29);
		x += 124;
		addButton(x, actionY, "END", addEndMarker, 66, 29);
		x += 72;
		fileTypeButton = addButton(x, actionY, "TYPE: LYRICS", toggleFileType, 132, 29);
		fileTypeButton.text.setFormat(Paths.font("vcr.ttf"), 11, FlxColor.WHITE, CENTER);

		refreshLineList();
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
		button.hoverStyle.bgColor = 0xFF5A7187;
		button.hoverStyle.textColor = FlxColor.WHITE;
		button.hoverStyle.bgAlpha = 1;
		button.clickStyle.bgColor = 0xFF4CAF50;
		button.clickStyle.textColor = FlxColor.WHITE;
		button.clickStyle.bgAlpha = 1;
		button.text.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, CENTER);
		button.text.antialiasing = true;
		button.scrollFactor.set();
		add(button);
		return button;
	}

	function makeInput(x:Float, y:Float, width:Int, value:String, size:Int):PsychUIInputText
	{
		var input = new PsychUIInputText(x, y, width, value, size);
		input.bg.color = 0xFFB7C3CE;
		input.bg.alpha = 1;
		input.behindText.color = 0xFFF1F4F6;
		input.textObj.color = 0xFF101820;
		input.textObj.setFormat(Paths.font("vcr.ttf"), size, 0xFF101820, LEFT);
		input.textObj.antialiasing = true;
		input.scrollFactor.set();
		return input;
	}

	function releaseInputFocus():Void
	{
		FlxG.stage.window.textInputEnabled = false;
		PsychUIInputText.focusOn = null;
	}

	function loadAvailableMods():Void
	{
		mods = [];
		for (folder in Mods.getModDirectories())
		{
			if (NativeFileSystem.isDirectory('mods/$folder/songs'))
				mods.push(folder);
		}
		mods.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));

		if (mods.length == 0)
		{
			selectedMod = "";
			modNameText.text = "No mod with a songs folder found";
			songs = [];
			songInput.text = "";
			setStatus("Install/select a mod containing mods/<mod>/songs.");
			refreshLineList();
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
		selectedMod = mods[modIndex];
		Mods.currentModDirectory = selectedMod;
		modNameText.text = selectedMod;
		songs = [];
		var songRoot = 'mods/$selectedMod/songs';
		for (folder in NativeFileSystem.readDirectory(songRoot))
		{
			var normalized = Paths.formatToSongPath(folder);
			var folderPath = '$songRoot/$normalized';
			var instPath = '$folderPath/Inst.${Paths.SOUND_EXT}';
			if (NativeFileSystem.isDirectory(folderPath) && NativeFileSystem.exists(instPath) && !songs.contains(normalized))
				songs.push(normalized);
		}
		songs.sort(function(a:String, b:String) return a.toLowerCase() < b.toLowerCase() ? -1 : (a.toLowerCase() > b.toLowerCase() ? 1 : 0));
		songIndex = 0;
		songInput.text = songs.length > 0 ? songs[0] : "";
		selectedSong = "";
		stopAudio();
		entries = [];
		editingIndex = -1;
		lineOffset = 0;
		timeInput.text = "00:00.000";
		clearLyricsInput();
		if (authorInput != null) authorInput.text = "Unknown";
		lastExportedSnapshot = getLyricsSnapshot();
		setStatus(songs.length > 0 ? 'Found ${songs.length} song(s). Press RELOAD SONG.' : 'This mod has no song folders with an instrumental.');
		refreshLineList();
	}

	function changeSong(change:Int):Void
	{
		if (songs.length == 0) return;
		songIndex = (songIndex + change) % songs.length;
		if (songIndex < 0) songIndex += songs.length;
		songInput.text = songs[songIndex];
		clearLoadedSong();
	}

	function clearLoadedSong():Void
	{
		selectedSong = "";
		stopAudio();
		entries = [];
		nextOrder = 0;
		editingIndex = -1;
		lineOffset = 0;
		clearLyricsInput();
		if (authorInput != null) authorInput.text = "Unknown";
		timeInput.text = "00:00.000";
		lastExportedSnapshot = getLyricsSnapshot();
		refreshLineList();
		setStatus("Song selection changed. Press RELOAD SONG to load it.");
	}

	function reloadSong():Void
	{
		if (selectedMod.length == 0)
		{
			setStatus("Select a mod first.");
			return;
		}
		var requested = StringTools.trim(songInput.text == null ? "" : songInput.text);
		if (requested.length == 0)
		{
			setStatus("Enter or select a song folder name.");
			return;
		}

		var normalized = Paths.formatToSongPath(requested);
		var match:String = null;
		for (song in songs)
		{
			if (Paths.formatToSongPath(song) == normalized)
			{
				match = song;
				break;
			}
		}
		if (match == null)
		{
			setStatus('Song "$requested" was not found in this mod or has no Inst.${Paths.SOUND_EXT}.');
			return;
		}

		selectedSong = match;
		songInput.text = selectedSong;
		songIndex = songs.indexOf(selectedSong);
		Mods.currentModDirectory = selectedMod;

		if (authorInput != null) authorInput.text = "Unknown";
		stopAudio();
		entries = [];
		lastExportedSnapshot = getLyricsSnapshot();
		nextOrder = 0;
		editingIndex = -1;
		lineOffset = 0;
		clearLyricsInput();
		timeInput.text = "00:00.000";
		refreshLineList();
		try
		{
			var instPath = 'mods/$selectedMod/songs/$selectedSong/Inst.${Paths.SOUND_EXT}';
			if (!NativeFileSystem.exists(instPath))
			{
				setStatus('Instrumental not found: $instPath');
				return;
			}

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
		}
		catch (e:Dynamic)
		{
			stopAudio();
			setStatus('Error loading instrumental: ${Std.string(e)}');
			return;
		}

		loadExistingLyrics();
		if (audioPreview != null && audioPreview.voiceLabels.length > 0)
			setStatus("Detected audio tracks: " + audioPreview.voiceLabels.join(" / "));
		refreshPlaybackUi();
		refreshLineList();
	}

	function loadExistingLyrics():Void
	{
		entries = [];
		nextOrder = 0;
		editingIndex = -1;
		lineOffset = 0;
		if (authorInput != null) authorInput.text = "Unknown";

		var fileName = getLyricsFileName();
		var songFolder = Paths.formatToSongPath(selectedSong);
		var path = 'mods/$selectedMod/data/$songFolder/$fileName';
		if (!NativeFileSystem.exists(path))
		{
			timeInput.text = "00:00.000";
			clearLyricsInput();
			setStatus('No $selectedFileType file found. Export saves/$fileName and copy it to mods/$selectedMod/data/$songFolder/.');
			lastExportedSnapshot = getLyricsSnapshot();
			return;
		}

		try
		{
			var raw = NativeFileSystem.getContent(path);
			if (raw == null || StringTools.trim(raw).length == 0)
				throw "The lyrics file is empty.";

			var imported = objects.LyricsDisplay.readEntries(raw, selectedSong, selectedFileType);
			if (imported == null)
				throw 'Invalid $fileName or its top-level "song" field does not match "$selectedSong".';

			var parsedDocument:Dynamic = Json.parse(raw);
			var rawAuthor:Dynamic = Reflect.field(parsedDocument, "author");
			if (Std.isOfType(rawAuthor, String))
			{
				var importedAuthor:String = StringTools.trim(cast rawAuthor);
				authorInput.text = importedAuthor.length > 0 ? importedAuthor : "Unknown";
			}

			var index:Int = 0;
			for (item in imported)
			{
				// Empty text is an explicit END marker and must survive editor imports.
				entries.push({time: item.time, text: item.text, order: index});
				index++;
			}
			nextOrder = index;
			sortEntries();
			setStatus('Loaded ${entries.length} line(s) from $fileName.');
		}
		catch (e:Dynamic)
		{
			entries = [];
			nextOrder = 0;
			setStatus('Could not import $fileName: ${Std.string(e)}');
		}

		clearLyricsInput();
		timeInput.text = "00:00.000";
		refreshLineList();
		lastExportedSnapshot = getLyricsSnapshot();
	}

	function sortEntries():Void
	{
		entries.sort(function(a:LyricsEditorEntry, b:LyricsEditorEntry)
		{
			if (a.time < b.time) return -1;
			if (a.time > b.time) return 1;
			return a.order - b.order;
		});
	}

	function selectVisibleLine(slot:Int):Void
	{
		var index = lineOffset + slot;
		if (index < 0 || index >= entries.length) return;
		editingIndex = index;
		setLyricsInputText(entries[index].text);
		timeInput.text = formatTime(entries[index].time);
		refreshLineList();
		setStatus(StringTools.trim(entries[index].text).length == 0
			? 'END marker @ ${formatTime(entries[index].time)}'
			: 'Line ${index + 1} | SYNC=now | APPLY=set');
	}

	function scrollLines(change:Int):Void
	{
		if (lineScrollAnimating) return;
		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		var target = Std.int(FlxMath.bound(lineOffset + change, 0, maxOffset));
		startLineScroll(target);
	}

	function toggleScrollAnimation():Void
	{
		scrollAnimationEnabled = !scrollAnimationEnabled;
		if (scrollAnimationButton != null)
			scrollAnimationButton.label = scrollAnimationEnabled ? "SCROLL ANIM: ON" : "SCROLL ANIM: OFF";

		// When animation is disabled mid-slide, settle immediately at its intended destination.
		if (!scrollAnimationEnabled && lineScrollAnimating)
		{
			lineScrollAnimating = false;
			lineOffset = lineScrollTargetOffset;
			for (slot in 0...lineButtons.length)
				lineButtons[slot].y = lineScrollBaseY[slot];
			refreshLineRows();
			updateLineProgress();
		}
	}

	function stopLineScrollAnimation(snapToTarget:Bool = false):Void
	{
		if (lineScrollAnimating && snapToTarget)
			lineOffset = lineScrollTargetOffset;

		lineScrollAnimating = false;
		lineScrollElapsed = 0;
		for (slot in 0...lineButtons.length)
		{
			lineButtons[slot].y = lineScrollBaseY[slot];
			var fill = lineProgressFills[slot];
			if (fill != null)
			{
				fill.y = lineScrollBaseY[slot] + 3;
				fill.visible = false;
			}
		}
	}

	function updateLineScrollbarVisual(displayOffset:Float = -1):Void
	{
		if (lineScrollbarTrack == null || lineScrollbarThumb == null) return;

		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		var canScroll:Bool = maxOffset > 0;
		lineScrollbarTrack.visible = canScroll;
		lineScrollbarThumb.visible = canScroll;
		if (!canScroll)
		{
			lineScrollbarDragging = false;
			return;
		}

		var offset:Float = displayOffset >= 0 ? displayOffset : lineOffset;
		var travel:Float = Math.max(0, lineScrollbarTrackHeight - SCROLLBAR_THUMB_HEIGHT);
		var ratio:Float = maxOffset > 0 ? FlxMath.bound(offset / maxOffset, 0, 1) : 0;
		lineScrollbarThumb.x = lineScrollbarTrackX - 5;
		lineScrollbarThumb.y = lineScrollbarTrackY + travel * ratio;
	}

	function updateLineScrollbarDrag(pointerY:Float):Void
	{
		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		var travel:Float = Math.max(0, lineScrollbarTrackHeight - SCROLLBAR_THUMB_HEIGHT);
		if (maxOffset <= 0 || travel <= 0) return;

		var thumbY:Float = FlxMath.bound(pointerY - lineScrollbarDragOffset,
			lineScrollbarTrackY, lineScrollbarTrackY + travel);
		var ratio:Float = FlxMath.bound((thumbY - lineScrollbarTrackY) / travel, 0, 1);
		var targetOffset:Int = Std.int(Math.round(ratio * maxOffset));
		if (targetOffset == lineOffset) return;

		// Manual dragging is immediate and takes priority over any in-flight slide.
		lineScrollAnimating = false;
		lineOffset = targetOffset;
		for (slot in 0...lineButtons.length)
			lineButtons[slot].y = lineScrollBaseY[slot];
		refreshLineRows();
	}

	function updateLineScrollbarInput():Void
	{
		// The exit dialog owns all pointer input while it is open.
		if (exitPromptOpen || lineScrollbarThumb == null) return;
		if (!lineScrollbarDragging && PsychUIInputText.focusOn != null) return;

		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		if (maxOffset <= 0)
		{
			lineScrollbarDragging = false;
			return;
		}

		var pointer = FlxG.mouse.getPositionInCameraView(FlxG.camera);
		if (!lineScrollbarDragging && FlxG.mouse.justPressed
			&& pointer.x >= lineScrollbarHitLeft && pointer.x <= lineScrollbarHitRight
			&& pointer.y >= lineScrollbarTrackY - 4
			&& pointer.y <= lineScrollbarTrackY + lineScrollbarTrackHeight + 4)
		{
			// Finish an automatic/manual slide cleanly before taking ownership of input.
			stopLineScrollAnimation(true);
			refreshLineRows();
			lineScrollbarDragging = true;

			// While audio is playing, suspend auto-follow until the next lyric starts.
			// This prevents the playhead from fighting the user's finger.
			if (audioPlaying)
			{
				manualScrollPauseUntilNextLine = true;
				manualScrollPauseIndex = getActiveLyricIndex();
			}

			var thumbTop = lineScrollbarThumb.y;
			var thumbBottom = thumbTop + SCROLLBAR_THUMB_HEIGHT;
			lineScrollbarDragOffset = pointer.y >= thumbTop && pointer.y <= thumbBottom
				? pointer.y - thumbTop : SCROLLBAR_THUMB_HEIGHT * 0.5;
			updateLineScrollbarDrag(pointer.y);
		}

		if (lineScrollbarDragging)
		{
			if (FlxG.mouse.pressed)
				updateLineScrollbarDrag(pointer.y);
			if (FlxG.mouse.released)
				lineScrollbarDragging = false;
		}
	}

	function startLineScroll(targetOffset:Int):Void
	{
		if (lineScrollAnimating || lineScrollbarDragging) return;
		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		targetOffset = Std.int(FlxMath.bound(targetOffset, 0, maxOffset));
		if (targetOffset == lineOffset) return;
		if (!scrollAnimationEnabled)
		{
			lineScrollAnimating = false;
			lineOffset = targetOffset;
			for (slot in 0...lineButtons.length)
				lineButtons[slot].y = lineScrollBaseY[slot];
			refreshLineRows();
			updateLineProgress();
			return;
		}
		lineScrollStartOffset = lineOffset;
		lineScrollTargetOffset = targetOffset;
		lineScrollElapsed = 0;
		lineScrollAnimating = true;
	}

	function updateLineScroll(elapsed:Float):Void
	{
		if (!lineScrollAnimating) return;
		lineScrollElapsed += elapsed;
		var t:Float = FlxMath.bound(lineScrollElapsed / lineScrollDuration, 0, 1);
		// Smooth ease-out without overshoot: rows must never bounce beyond
		// the list viewport at either edge during a transition.
		var eased:Float = 1 - Math.pow(1 - t, 3);
		var distance:Float = (lineScrollTargetOffset - lineScrollStartOffset) * 37;
		var offsetY:Float = -distance * eased;
		var displayedOffset:Float = lineScrollStartOffset
			+ (lineScrollTargetOffset - lineScrollStartOffset) * eased;
		updateLineScrollbarVisual(displayedOffset);
		for (slot in 0...lineButtons.length)
		{
			var y:Float = lineScrollBaseY[slot] + offsetY;
			lineButtons[slot].y = y;
			var fill = lineProgressFills[slot];
			fill.y = y + 3;
			// Only render complete cards inside the list viewport. This prevents
			// their rounded backgrounds/text from protruding over the header or panel edge.
			var viewportTop:Float = lineScrollBaseY[0];
			var viewportBottom:Float = lineScrollBaseY[lineScrollBaseY.length - 1] + 33;
			lineButtons[slot].visible = y >= viewportTop && y + 33 <= viewportBottom;
			fill.visible = false;
		}
		if (t >= 1)
		{
			lineScrollAnimating = false;
			lineOffset = lineScrollTargetOffset;
			for (slot in 0...lineButtons.length)
				lineButtons[slot].y = lineScrollBaseY[slot];
			refreshLineRows();
			updateLineProgress();
		}
	}

	function refreshLineList():Void
	{
		// List mutations/reloads can happen mid-animation. Always settle old row
		// positions before rebuilding them so no stale offset survives a refresh.
		stopLineScrollAnimation();
		if (entries.length == 0)
		{
			lineScrollbarDragging = false;
			manualScrollPauseUntilNextLine = false;
			manualScrollPauseIndex = -1;
		}
		var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
		lineOffset = Std.int(FlxMath.bound(lineOffset, 0, maxOffset));
		refreshLineRows();
		updateLineProgress();
	}

	function refreshLineRows():Void
	{
		for (slot in 0...lineButtons.length)
		{
			var index = lineOffset + slot;
			var button = lineButtons[slot];
			if (index < entries.length)
			{
				var entry = entries[index];
				var lineText = StringTools.replace(entry.text, "\n", " / ");
				if (lineText.length > 58) lineText = lineText.substr(0, 55) + "...";
				var marker = index == editingIndex ? "> " : "  ";
				button.label = '$marker[${formatTime(entry.time)}]  $lineText';
				button.visible = true;
				button.normalStyle.bgColor = index == editingIndex ? 0xFF46634C : 0xFF344252;
			}
			else
			{
				button.label = "";
				button.visible = false;
			}
		}

		if (listPreviousButton != null) listPreviousButton.visible = lineOffset > 0;
		if (listNextButton != null) listNextButton.visible = lineOffset + visibleRowCount < entries.length;
		updateLineScrollbarVisual();
	}

	function getActiveLyricIndex():Int
	{
		if (audio == null || audioLength <= 0 || entries.length == 0) return -1;

		var playbackTime:Float = FlxMath.bound(audio.time, 0, audioLength);
		// Upper-bound binary search also handles multiple lyrics with the same timestamp.
		var low:Int = 0;
		var high:Int = entries.length;
		while (low < high)
		{
			var mid = Std.int((low + high) * 0.5);
			if (entries[mid].time <= playbackTime)
				low = mid + 1;
			else
				high = mid;
		}

		var activeIndex:Int = low - 1;
		// END rows are timing markers, not lyric rows.
		if (activeIndex >= 0 && StringTools.trim(entries[activeIndex].text).length == 0)
			activeIndex = -1;
		return activeIndex;
	}

	/**
	 * Shows one fixed green playhead on the active lyric row.
	 * Rows already passed are cleared; playback automatically keeps the active row visible.
	 */
	function updateLineProgress():Void
	{
		if (lineProgressFills == null || lineButtons == null) return;

		var hasAudio:Bool = audio != null && audioLength > 0 && entries.length > 0;
		var activeIndex:Int = hasAudio ? getActiveLyricIndex() : -1;

		if (audioPlaying && activeIndex >= 0)
		{
			if (manualScrollPauseUntilNextLine && activeIndex != manualScrollPauseIndex)
			{
				manualScrollPauseUntilNextLine = false;
				manualScrollPauseIndex = activeIndex;
			}

			// Manual scrollbar use wins until a new lyric begins; then normal
			// playback-follow resumes, without interrupting an active finger drag.
			if (!manualScrollPauseUntilNextLine && !lineScrollbarDragging)
			{
				var nextOffset = lineOffset;
				if (activeIndex < lineOffset)
					nextOffset = activeIndex;
				else if (activeIndex >= lineOffset + visibleRowCount)
					nextOffset = activeIndex - visibleRowCount + 1;

				var maxOffset = Std.int(Math.max(0, entries.length - visibleRowCount));
				nextOffset = Std.int(FlxMath.bound(nextOffset, 0, maxOffset));
				if (nextOffset != lineOffset && !lineScrollAnimating)
					startLineScroll(nextOffset);
			}
		}

		for (slot in 0...lineProgressFills.length)
		{
			var fill = lineProgressFills[slot];
			if (fill == null) continue;

			var index = lineOffset + slot;
			if (!hasAudio || index != activeIndex || slot >= lineButtons.length || !lineButtons[slot].visible)
			{
				fill.visible = false;
				continue;
			}

			var rowButton = lineButtons[slot];
			// The active lyric row receives one full-width translucent green overlay.
			// It appears at the lyric timestamp and remains until the next line/END.
			var rowWidth:Float = Math.max(1, rowButton.bg.width - 6);
			var rowHeight:Int = Std.int(Math.max(1, rowButton.bg.height - 6));
			if (fill.frameWidth != Std.int(rowWidth) || fill.frameHeight != rowHeight)
			{
				fill.makeGraphic(Std.int(rowWidth), rowHeight, 0xFF70D68C);
				fill.alpha = 0.30;
			}
			fill.x = rowButton.x + 3;
			fill.y = rowButton.y + 3;
			fill.visible = true;
		}
	}

	function getLyricsInputText():String
	{
		var first = lyricInput != null && lyricInput.text != null ? lyricInput.text : "";
		var second = lyricInputSecond != null && lyricInputSecond.text != null ? lyricInputSecond.text : "";
		first = StringTools.trim(first);
		second = StringTools.trim(second);
		if (first.length == 0) return second;
		if (second.length == 0) return first;
		return first + "\n" + second;
	}

	function setLyricsInputText(value:String):Void
	{
		var normalized = value == null ? "" : StringTools.replace(value, "\r\n", "\n");
		normalized = StringTools.replace(normalized, "\r", "\n");
		var parts = normalized.split("\n");
		var first = parts.length > 0 ? parts[0] : "";
		var second = parts.length > 1 ? parts.slice(1).join(" ") : "";
		if (lyricInput != null) lyricInput.text = first;
		if (lyricInputSecond != null) lyricInputSecond.text = second;
	}

	function clearLyricsInput():Void
	{
		if (lyricInput != null) lyricInput.text = "";
		if (lyricInputSecond != null) lyricInputSecond.text = "";
	}

	function syncLine():Void
	{
		var lineText = StringTools.trim(getLyricsInputText());
		if (lineText.length == 0)
		{
			setStatus("Write the lyric line before synchronizing it.");
			return;
		}
		if (audio == null)
		{
			setStatus("Load a song before synchronizing lyrics.");
			return;
		}

		var stamp = Std.int(Math.max(0, Math.round(audio.time)));
		var target:LyricsEditorEntry;
		if (editingIndex >= 0 && editingIndex < entries.length)
		{
			target = entries[editingIndex];
			target.time = stamp;
			target.text = lineText;
		}
		else
		{
			target = {time: stamp, text: lineText, order: nextOrder++};
			entries.push(target);
		}

		sortEntries();
		editingIndex = -1;
		lineOffset = Std.int(Math.max(0, entries.indexOf(target) - visibleRowCount + 1));
		clearLyricsInput();
		timeInput.text = formatTime(stamp);
		refreshLineList();
		setStatus('Synchronized at ${formatTime(stamp)}. Type the next line.');
	}

	function applyManualLine():Void
	{
		var lineText = StringTools.trim(getLyricsInputText());
		if (lineText.length == 0)
		{
			setStatus("Write a lyric line before applying it.");
			return;
		}
		var stamp = parseTime(timeInput.text);
		if (stamp == null)
		{
			setStatus("Invalid time. Use MM:SS.mmm, for example 05:55.200.");
			return;
		}

		var target:LyricsEditorEntry;
		if (editingIndex >= 0 && editingIndex < entries.length)
		{
			target = entries[editingIndex];
			target.time = stamp;
			target.text = lineText;
		}
		else
		{
			target = {time: stamp, text: lineText, order: nextOrder++};
			entries.push(target);
		}

		sortEntries();
		editingIndex = -1;
		lineOffset = Std.int(Math.max(0, entries.indexOf(target) - visibleRowCount + 1));
		clearLyricsInput();
		timeInput.text = formatTime(stamp);
		refreshLineList();
		setStatus('Saved line at ${formatTime(stamp)}.');
	}

	function addEndMarker():Void
	{
		if (selectedSong.length == 0)
		{
			setStatus("Load a song before adding an END marker.");
			return;
		}

		// Prefer the actual audio cursor. Without a loaded track, use the editable time field.
		var stamp:Null<Int> = audio != null ? currentAudioTime() : parseTime(timeInput.text);
		if (stamp == null)
		{
			setStatus("Invalid END time. Use MM:SS.mmm.");
			return;
		}

		var target:LyricsEditorEntry = null;
		if (editingIndex >= 0 && editingIndex < entries.length
			&& StringTools.trim(entries[editingIndex].text).length == 0)
			target = entries[editingIndex];
		else if (entries.length > 0 && StringTools.trim(entries[entries.length - 1].text).length == 0)
			target = entries[entries.length - 1];

		if (entries.length == 0)
		{
			setStatus("Add at least one lyric line before END.");
			return;
		}

		var latestTime:Int = -1;
		for (entry in entries)
		{
			if (entry != target && entry.time > latestTime) latestTime = entry.time;
		}
		if (stamp <= latestTime)
		{
			setStatus("END must be later than every existing lyric timestamp.");
			return;
		}

		if (target == null)
		{
			target = {time: stamp, text: "", order: nextOrder++};
			entries.push(target);
		}
		else
			target.time = stamp;

		sortEntries();
		editingIndex = entries.indexOf(target);
		lineOffset = Std.int(Math.max(0, editingIndex - visibleRowCount + 1));
		clearLyricsInput();
		timeInput.text = formatTime(stamp);
		refreshLineList();
		setStatus('END marker added at ${formatTime(stamp)}. The previous lyric will use its normal exit animation.');
	}

	function newLine():Void
	{
		editingIndex = -1;
		clearLyricsInput();
		timeInput.text = formatTime(currentAudioTime());
		lyricInput.resetCaret();
		lyricInputSecond.resetCaret();
		refreshLineList();
		setStatus("New line ready. Write it and press SYNC when it is sung.");
	}

	function deleteSelectedLine():Void
	{
		if (editingIndex < 0 || editingIndex >= entries.length)
		{
			setStatus("Select a lyric line first.");
			return;
		}
		entries.splice(editingIndex, 1);
		editingIndex = -1;
		clearLyricsInput();
		timeInput.text = formatTime(currentAudioTime());
		lineOffset = Std.int(FlxMath.bound(lineOffset, 0, Math.max(0, entries.length - visibleRowCount)));
		refreshLineList();
		setStatus("Selected lyric line deleted.");
	}


	function getLyricsSnapshot():String
	{
		var snapshot:Array<Dynamic> = [];
		for (entry in entries) snapshot.push({time: entry.time, text: entry.text});

		var author:String = authorInput != null && authorInput.text != null
			? StringTools.trim(authorInput.text) : "";
		if (author.length == 0) author = "Unknown";
		var fileType:String = selectedFileType == "subtitles" ? "subtitles" : "lyrics";
		return Json.stringify({lines: snapshot, type: fileType, author: author});
	}

	function hasUnexportedChanges():Bool
	{
		if (getLyricsSnapshot() != lastExportedSnapshot) return true;
		if (StringTools.trim(getLyricsInputText()).length > 0) return true;
		if (editingIndex >= 0 && editingIndex < entries.length)
		{
			var entry = entries[editingIndex];
			if (getLyricsInputText() != entry.text || timeInput.text != formatTime(entry.time)) return true;
		}
		return false;
	}

	function showSaveToast(title:String, detail:String = ""):Void
	{
		if (toastPanel == null)
		{
			var toastWidth:Int = 370;
			var toastHeight:Int = 56;
			var toastX:Float = (FlxG.width - toastWidth) * 0.5;
			toastTargetY = FlxG.height - toastHeight - 24;
			toastPanel = new FlxSprite(toastX, toastTargetY + 12).makeGraphic(toastWidth, toastHeight, FlxColor.TRANSPARENT);
			FlxSpriteUtil.drawRoundRect(toastPanel, 0, 0, toastWidth, toastHeight, 12, 12, 0xEE202A35);
			toastPanel.scrollFactor.set();
			toastPanel.alpha = 0;
			add(toastPanel);

			toastTitle = new FlxText(toastX + 10, toastTargetY + 6, toastWidth - 20, "", 14);
			toastTitle.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, CENTER);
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

	function getLyricsFileName():String
	{
		return '$selectedFileType-${Paths.formatToSongPath(selectedSong)}.json';
	}

	function toggleFileType():Void
	{
		selectedFileType = selectedFileType == "lyrics" ? "subtitles" : "lyrics";
		if (fileTypeButton != null)
			fileTypeButton.label = selectedFileType == "lyrics" ? "TYPE: LYRICS" : "TYPE: SUBTITLES";
		setStatus('Export type: $selectedFileType. Reload the song to import that file.');
	}

	function exportLyrics():Bool
	{
		if (selectedMod.length == 0 || selectedSong.length == 0)
		{
			setStatus("Select and reload a song before exporting.");
			return false;
		}
		if (StringTools.trim(getLyricsInputText()).length > 0)
		{
			setStatus("Finish the current line with SYNC or APPLY before exporting.");
			return false;
		}

		sortEntries();
		var outputLines:Array<Dynamic> = [];
		for (entry in entries)
			outputLines.push({time: entry.time, text: entry.text});

		var formattedSong = Paths.formatToSongPath(selectedSong);
		var fileName = getLyricsFileName();
		var exportType:String = selectedFileType == "subtitles" ? "subtitles" : "lyrics";
		var outputDocument:Dynamic = {song: formattedSong};
		Reflect.setField(outputDocument, selectedFileType, outputLines);

		// Keep existing root metadata (including visualStyle) when re-exporting a mod file.
		// The editor still exports to saves/ as before; it never overwrites the mod JSON here.
		var sourcePaths:Array<String> = [
			"mods/" + selectedMod + "/data/" + formattedSong + "/" + fileName
		];

		for (sourcePath in sourcePaths)
		{
			if (!NativeFileSystem.exists(sourcePath)) continue;
			try
			{
				var sourceDocument:Dynamic = Json.parse(NativeFileSystem.getContent(sourcePath));
				var sourceSong:Dynamic = Reflect.field(sourceDocument, "song");
				var sourceField = selectedFileType == "subtitles" ? "subtitles" : "lyrics";
				var sourceLines:Dynamic = Reflect.field(sourceDocument, sourceField);
				if (Std.isOfType(sourceSong, String)
					&& Paths.formatToSongPath(Std.string(sourceSong)) == formattedSong
					&& Std.isOfType(sourceLines, Array))
				{
					Reflect.setField(sourceDocument, "song", formattedSong);
					Reflect.setField(sourceDocument, sourceField, outputLines);
					if (sourceField == "subtitles") Reflect.deleteField(sourceDocument, "lyrics");
					else Reflect.deleteField(sourceDocument, "subtitles");
					outputDocument = sourceDocument;
					break;
				}
			}
			catch (e:Dynamic)
			{
				trace("Existing lyrics metadata could not be preserved during export: " + Std.string(e));
			}
		}

		var exportedAuthor:String = authorInput != null && authorInput.text != null
			? StringTools.trim(authorInput.text) : "";
		if (exportedAuthor.length == 0) exportedAuthor = "Unknown";
		Reflect.setField(outputDocument, selectedFileType, outputLines);
		Reflect.deleteField(outputDocument, selectedFileType == "subtitles" ? "lyrics" : "subtitles");
		Reflect.setField(outputDocument, "type", exportType);
		Reflect.setField(outputDocument, "author", exportedAuthor);

		// Build the top-level JSON text directly so field order does not depend on Reflect.fields().
		var orderedFields:Array<String> = ["song", "author", "type"];
		for (field in Reflect.fields(outputDocument))
		{
			if (field == "song" || field == "author" || field == "type" || field == "visualStyle") continue;
			orderedFields.push(field);
		}
		if (Reflect.hasField(outputDocument, "visualStyle")) orderedFields.push("visualStyle");
		var serializedFields:Array<String> = [];
		for (field in orderedFields)
		{
			var valueJson = Json.stringify(Reflect.field(outputDocument, field), null, "  ");
			valueJson = "  " + StringTools.replace(valueJson, "\n", "\n  ");
			serializedFields.push("  " + Json.stringify(field) + ": " + valueJson);
		}
		var json = "{\n" + serializedFields.join(",\n") + "\n}";

		#if sys
		var exportPath = 'saves/$fileName';
		if (StorageUtil.saveContentVerified(fileName, json))
		{
			showSaveToast("SUCCESSFUL EXPORT!", exportPath);
			setStatus('Export verified. Copy to mods/$selectedMod/data/${Paths.formatToSongPath(selectedSong)}/$fileName.');
			lastExportedSnapshot = getLyricsSnapshot();
			return true;
		}
		else
		{
			showSaveToast("EXPORT FAILED");
			setStatus("The JSON could not be written and verified in the save folder.");
			return false;
		}
		#else
		setStatus("Export is unavailable on this target because file-system access is disabled.");
		return false;
		#end
	}

	function parseTime(value:String):Null<Int>
	{
		if (value == null) return null;
		var trimmed = StringTools.trim(value);
		var pattern = ~/^(\d{1,6}):(\d{1,2})(?:\.(\d{1,3}))?$/;
		if (!pattern.match(trimmed)) return null;

		var minutes = Std.parseInt(pattern.matched(1));
		var seconds = Std.parseInt(pattern.matched(2));
		var millisText = pattern.matched(3);
		if (millisText == null || millisText.length == 0) millisText = "0";
		while (millisText.length < 3) millisText += "0";
		var millis = Std.parseInt(millisText);
		if (minutes == null || seconds == null || millis == null || seconds > 59 || millis > 999) return null;
		return (minutes * 60 + seconds) * 1000 + millis;
	}

	function formatTime(milliseconds:Float):String
	{
		var total = Std.int(Math.max(0, Math.round(milliseconds)));
		var minutes = Std.int(total / 60000);
		var seconds = Std.int((total % 60000) / 1000);
		var millis = total % 1000;
		return pad2(minutes) + ":" + pad2(seconds) + "." + StringTools.lpad(Std.string(millis), "0", 3);
	}

	function pad2(value:Int):String
		return StringTools.lpad(Std.string(value), "0", 2);

	function currentAudioTime():Int
		return audio != null ? Std.int(Math.max(0, Math.round(audio.time))) : 0;

	function restartAudio():Void
	{
		if (audioPreview == null || audio == null) return;
		audioPreview.restart();
		audioPlaying = audioPreview.isPlaying;
		refreshPlaybackUi();
	}

	function togglePlayback():Void
	{
		if (audio == null)
		{
			setStatus("Load a song first.");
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

		var time = currentAudioTime();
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
			progressFill.setGraphicSize(fillWidth, 6);
			progressFill.updateHitbox();
			lastRenderedProgressWidth = fillWidth;
		}
		updateLineProgress();
	}

	function setStatus(value:String):Void
	{
		if (statusText != null) statusText.text = value;
	}

	override public function update(elapsed:Float)
	{
		super.update(elapsed);
		updateLineScrollbarInput();
		updateSaveToast(elapsed);
		updateLineScroll(elapsed);
		if (audioPreview != null) audioPreview.updateSync();
		if (audio != null)
		{
			audioPlaying = audioPreview != null && audioPreview.isPlaying;
			refreshPlaybackUi();
		}

		if (!exitPromptOpen && PsychUIInputText.focusOn == null && controls.BACK)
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
		lineScrollbarDragging = false;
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

		exitPromptDetail = new FlxText(panelX + 14, panelY + 53, panelW - 28, "You haven't exported your changes yet.", 12);
		exitPromptDetail.setFormat(Paths.font("vcr.ttf"), 12, FlxColor.WHITE, CENTER);
		exitPromptDetail.antialiasing = true;
		exitPromptDetail.scrollFactor.set();
		add(exitPromptDetail);

		var buttonW:Int = Std.int((panelW - 42) / 2);
		var buttonY:Float = panelY + 104;
		exitPromptKeepButton = addButton(panelX + 14, buttonY, "EXPORT & EXIT", function()
		{
			if (exportLyrics()) finishExit();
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
		if (hasUnexportedChanges())
		{
			openExitPrompt();
			return;
		}
		finishExit();
	}

	override public function destroy()
	{
		stopAudio();
		if (PsychUIInputText.focusOn != null)
			releaseInputFocus();
		Mods.currentModDirectory = previousModDirectory;
		super.destroy();
	}
}
