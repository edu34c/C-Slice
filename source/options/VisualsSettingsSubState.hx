package options;

import objects.Note;
import objects.StrumNote;
import objects.NoteSplash;
import objects.Alphabet;
import options.Option;

class VisualsSettingsSubState extends BaseOptionsMenu
{
	public static var pauseMusics:Array<String> = ['None', 'Tea Time', 'Breakfast', 'Breakfast (Pico)', 'Breakfast (Pixel)'];
	var noteOptionID:Int = -1;
	var notes:FlxTypedGroup<StrumNote>;
	var splashes:FlxTypedGroup<NoteSplash>;
	var noteY:Float = 90;
	public function new()
	{
		title = Language.getPhrase('visuals_menu', 'Visuals Settings');
		rpcTitle = 'Visuals Settings Menu'; //for Discord Rich Presence

		// Preview objects are created only when their options are first opened.
		notes = new FlxTypedGroup<StrumNote>();
		splashes = new FlxTypedGroup<NoteSplash>();

		// options
		var mergedSkinLists:Array<Array<String>> = Mods.mergeAllTextsNamedBatch([
			'images/noteSkins/list.txt',
			'images/noteSplashes/list.txt',
			'images/holdCovers/list.txt'
		]);
		var noteSkins:Array<String> = mergedSkinLists[0];
		if(noteSkins.length > 0)
		{
			if(!noteSkins.contains(ClientPrefs.data.noteSkin))
				ClientPrefs.data.noteSkin = ClientPrefs.defaultData.noteSkin; //Reset to default if saved noteskin couldnt be found

			noteSkins.insert(0, ClientPrefs.defaultData.noteSkin); //Default skin always comes first
			var option:Option = new Option('Note Skins:',
				"Select your preferred Note skin.",
				'noteSkin',
				STRING,
				noteSkins);
			addOption(option);
			option.onChange = onChangeNoteSkin;
			noteOptionID = optionsArray.length - 1;
		}
		
		if (PlayState.SONG != null) PlayState.SONG.splashSkin = null; // Fix this component not working when entering from a song!
		var noteSplashes:Array<String> = mergedSkinLists[1];
		if(noteSplashes.length > 0)
		{
			if(!noteSplashes.contains(ClientPrefs.data.splashSkin))
				ClientPrefs.data.splashSkin = ClientPrefs.defaultData.splashSkin; //Reset to default if saved splashskin couldnt be found

			noteSplashes.insert(0, ClientPrefs.defaultData.splashSkin); //Default skin always comes first
			var option:Option = new Option('Note Splashes:',
				"Select your preferred Note Splash variation or turn it off.",
				'splashSkin',
				STRING,
				noteSplashes);
			addOption(option);
			option.onChange = onChangeSplashSkin;
		}

		var holdSkins:Array<String> = mergedSkinLists[2];
		if(holdSkins.length > 0)
		{
			if(!holdSkins.contains(ClientPrefs.data.holdSkin))
				ClientPrefs.data.holdSkin = ClientPrefs.defaultData.holdSkin; //Reset to default if saved splashskin couldnt be found
			holdSkins.remove(ClientPrefs.defaultData.holdSkin);
			holdSkins.insert(0, ClientPrefs.defaultData.holdSkin); //Default skin always comes first
			var option:Option = new Option('Hold Splashes:',
				"Select your preferred Hold Splash variation or turn it off.",
				'holdSkin',
				STRING,
				holdSkins);
			addOption(option);
		}

		var option:Option = new Option('Note Splash Opacity',
			'How much transparent should the Note Splashes be.',
			'splashAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		option.onChange = playNoteSplashes;

		var option:Option = new Option('Note Hold Splash Opacity',
			'How much transparent should the Note Hold Splash be.\n0% disables it.',
			'holdSplashAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Hide HUD',
			'If checked, hides most HUD elements.',
			'hideHud',
			BOOL);
		addOption(option);
		
		var option:Option = new Option('Time Bar:',
			"What should the Time Bar display?",
			'timeBarType',
			STRING,
			['Time Left', 'Time Elapsed', 'Song Name', 'Disabled']);
		addOption(option);

		var option:Option = new Option('Flashing Lights',
			"Uncheck this if you're sensitive to flashing lights!",
			'flashing',
			BOOL);
		addOption(option);

		var option:Option = new Option('Camera Zooms',
			"If unchecked, the camera won't zoom in on a beat hit.",
			'camZooms',
			BOOL);
		addOption(option);

		var cameraMovementOption:Option = new Option('Camera Movement',
			'Enables camera movement in the direction of each hit note.',
			'cameraMovement',
			BOOL);
		addOption(cameraMovementOption);

		var cameraMovementStrengthOption:Option = new Option('Camera Movement Strength',
			'Controls how far the camera moves for each note.',
			'cameraMovementStrength',
			FLOAT);
		cameraMovementStrengthOption.minValue = 0;
		cameraMovementStrengthOption.maxValue = 100;
		cameraMovementStrengthOption.changeValue = 1;
		cameraMovementStrengthOption.scrollSpeed = 10;
		cameraMovementStrengthOption.decimals = 0;
		cameraMovementStrengthOption.enabled = ClientPrefs.data.cameraMovement;
		addOption(cameraMovementStrengthOption);

		var cameraVelocityOption:Option = new Option('Camera Velocity',
			'Controls the camera follow speed after a note is hit.',
			'cameraMovementVelocity',
			FLOAT);
		cameraVelocityOption.minValue = 0.1;
		cameraVelocityOption.maxValue = 5;
		cameraVelocityOption.changeValue = 0.1;
		cameraVelocityOption.scrollSpeed = 0.5;
		cameraVelocityOption.decimals = 1;
		cameraVelocityOption.enabled = ClientPrefs.data.cameraMovement;
		addOption(cameraVelocityOption);

		var cameraReturnSpeedOption:Option = new Option('Camera Return Speed',
			'Controls how quickly the camera returns to its normal position.',
			'cameraMovementReturnSpeed',
			FLOAT);
		cameraReturnSpeedOption.minValue = 0.1;
		cameraReturnSpeedOption.maxValue = 10;
		cameraReturnSpeedOption.changeValue = 0.1;
		cameraReturnSpeedOption.scrollSpeed = 0.5;
		cameraReturnSpeedOption.decimals = 1;
		cameraReturnSpeedOption.enabled = ClientPrefs.data.cameraMovement;
		addOption(cameraReturnSpeedOption);

		var cameraReturnDelayOption:Option = new Option('Camera Return Delay',
			'Controls how long the camera waits before returning after a note.',
			'cameraMovementReturnDelay',
			FLOAT);
		cameraReturnDelayOption.minValue = 0;
		cameraReturnDelayOption.maxValue = 5;
		cameraReturnDelayOption.changeValue = 0.01;
		cameraReturnDelayOption.scrollSpeed = 0.1;
		cameraReturnDelayOption.decimals = 2;
		cameraReturnDelayOption.enabled = ClientPrefs.data.cameraMovement;
		addOption(cameraReturnDelayOption);

		cameraMovementOption.onChange = function()
		{
			var enabled:Bool = ClientPrefs.data.cameraMovement;
			cameraMovementStrengthOption.enabled = enabled;
			cameraVelocityOption.enabled = enabled;
			cameraReturnSpeedOption.enabled = enabled;
			cameraReturnDelayOption.enabled = enabled;
			refreshOptionStates();
		};

		var option:Option = new Option('Score Text Grow on Hit',
			"If unchecked, disables the Score text growing\neverytime you hit a note.",
			'scoreZoom',
			BOOL);
		addOption(option);

		var option:Option = new Option('Health Bar Opacity',
			'How much transparent should the health bar and icons be.',
			'healthBarAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		
		#if (TOUCH_CONTROLS_ALLOWED || mobile)
		var option:Option = new Option('Pause Background Opacity',
			'Adjusts the pause background opacity independently from Mobile Controls Opacity.',
			'pauseButtonBgAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Pause Icon Opacity',
			'Adjusts the pause icon opacity independently from Mobile Controls Opacity.',
			'pauseButtonIconAlpha',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		#end

		var option:Option = new Option('FPS Counter',
			'If unchecked, hides FPS Counter.',
			'showFPSOpacity',
			PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		option.onChange = onChangeFPSCounter;

		var option:Option = new Option('FPS Rework',
			'If checked, uses the reworked version of FPS counter.',
			'fpsRework',
			BOOL);
		addOption(option);
		option.onChange = onChangeFPSCounter;
		
		var option:Option = new Option('Pause Music:',
			"What song do you prefer for the Pause Screen?",
			'pauseMusic',
			STRING,
			pauseMusics);
		addOption(option);
		option.onChange = onChangePauseMusic;
		

		#if DISCORD_ALLOWED
		var option:Option = new Option('Discord Rich Presence',
			"Uncheck this to prevent accidental leaks, it will hide the Application from your \"Playing\" box on Discord",
			'discordRPC',
			BOOL);
		addOption(option);
		#end

		var option:Option = new Option('Combo Stacking',
			"If unchecked, Ratings and Combo won't stack, saving on System Memory and making them easier to read",
			'comboStacking',
			BOOL);
		addOption(option);

		super();
		add(notes);
		add(splashes);
		previewInitializationReady = true;
	}

	var previewInitializationReady:Bool = false;
	var previewInitPending:Bool = false;
	var previewInitFrames:Int = 0;
	var notesShown:Bool = false;
	var lastSelected:Int = -1;
	var notesInitialized:Bool = false;
	var splashesInitialized:Bool = false;

	function ensureNotePreviews():Void
	{
		if (notesInitialized) return;

		for (i in 0...Note.colArray.length)
		{
			var note:StrumNote = new StrumNote(370 + (560 / Note.colArray.length) * i, -200, i, 0);
			changeNoteSkin(note);
			notes.add(note);
		}

		notesInitialized = true;
	}

	function ensureSplashPreviews():Void
	{
		if (splashesInitialized) return;

		ensureNotePreviews();
		for (i in 0...Note.colArray.length)
		{
			if (i >= notes.members.length) break;

			var splash:NoteSplash = new NoteSplash(0, 0, NoteSplash.defaultNoteSplash + NoteSplash.getSplashSkinPostfix());
			splash.inEditor = true;
			splash.babyArrow = notes.members[i];
			splash.ID = i;
			splash.kill();
			splashes.add(splash);
		}

		splashesInitialized = true;
	}
	override function changeSelection(change:Float,usePrecision:Bool = false)
	{
		super.changeSelection(change,usePrecision);
		if(lastSelected == curSelected) return;
		lastSelected = curSelected;

		switch(curOption.variable)
		{
			case 'noteSkin', 'splashSkin', 'splashAlpha':
				if (!previewInitializationReady)
				{
					previewInitPending = true;
					return;
				}
				previewInitPending = false;
				showNotePreviews();

			default:
				previewInitPending = false;
				if(notesShown)
				{
					for (note in notes.members)
					{
						FlxTween.cancelTweensOf(note);
						FlxTween.tween(note, {y: -200}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
					}
				}
				notesShown = false;
		}
	}

	function showNotePreviews():Void
	{
		ensureNotePreviews();
		if(!notesShown)
		{
			for (note in notes.members)
			{
				FlxTween.cancelTweensOf(note);
				FlxTween.tween(note, {y: noteY}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
			}
		}
		notesShown = true;
		if(curOption.variable.startsWith('splash') && notes.members.length > 0 && Math.abs(notes.members[0].y - noteY) < 25)
			playNoteSplashes();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (!previewInitializationReady || !previewInitPending || notesInitialized) return;
		if (previewInitFrames == 0)
		{
			previewInitFrames++;
			return;
		}

		previewInitPending = false;
		if (curOption != null)
		{
			switch (curOption.variable)
			{
				case 'noteSkin', 'splashSkin', 'splashAlpha':
					showNotePreviews();
				default:
			}
		}
	}

	var changedMusic:Bool = false;
	function onChangePauseMusic()
	{
		if(ClientPrefs.data.pauseMusic == 'None')
			FlxG.sound.music.volume = 0;
		else
			FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)));

		changedMusic = true;
	}

	function onChangeNoteSkin()
	{
		ensureNotePreviews();
		notes.forEachAlive(function(note:StrumNote) {
			changeNoteSkin(note);
			note.centerOffsets();
			note.centerOrigin();
		});
	}

	function changeNoteSkin(note:StrumNote)
	{
		var skin:String = Note.defaultNoteSkin;
		var customSkin:String = skin + Note.getNoteSkinPostfix();
		if(Paths.fileExists('images/$customSkin.png', IMAGE)) skin = customSkin;

		note.texture = skin; // The texture setter loads the graphic and animations.
		note.playAnim('static');
	}

	function onChangeSplashSkin()
	{
		ensureSplashPreviews();
		var skin:String = NoteSplash.defaultNoteSplash + NoteSplash.getSplashSkinPostfix();
		for (splash in splashes)
			splash.loadSplash(skin);

		playNoteSplashes();
	}

	function playNoteSplashes()
	{
		ensureSplashPreviews();
		if (splashes.members.length == 0) return;

		var rand:Int = 0;
			if (splashes.members[0] != null && splashes.members[0].maxAnims > 1)
				rand = FlxG.random.int(0, splashes.members[0].maxAnims - 1); // For playing the same random animation on all 4 splashes
	
			for (splash in splashes)
			{
				splash.revive();
	
				splash.spawnSplashNote(0, 0, splash.ID, null, false);
				if (splash.maxAnims > 1)
					splash.noteData = splash.noteData % Note.colArray.length + (rand * Note.colArray.length);
	
				var anim:String = splash.playDefaultAnim();
				var conf = splash.config.animations.get(anim);
				var offsets:Array<Float> = [0, 0];
	
				var minFps:Int = 22;
				var maxFps:Int = 26;
				if (conf != null)
				{
					offsets = conf.offsets;
	
					minFps = conf.fps[0];
					if (minFps < 0) minFps = 0;
	
					maxFps = conf.fps[1];
					if (maxFps < 0) maxFps = 0;
				}
	
				splash.offset.set(10, 10);
				if (offsets != null)
				{
					splash.offset.x += offsets[0];
					splash.offset.y += offsets[1];
				}
	
				if (splash.animation.curAnim != null)
					splash.animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
			}
		}
	
	override function destroy()
	{
		if(changedMusic && !OptionsState.onPlayState) FlxG.sound.playMusic(Paths.music('freakyMenu'), 1, true);
		Note.globalRgbShaders = [];
		super.destroy();
	}

	function onChangeFPSCounter()
	{
		if(Main.debugDisplay != null){
			Main.debugDisplay.isAdvanced = ClientPrefs.data.fpsRework;
			Main.debugDisplay.visible = ClientPrefs.data.showFPSOpacity != 0;
			Main.debugDisplay.backgroundOpacity = ClientPrefs.data.showFPSOpacity;
		}
	}

}
