package options;

import options.Option;

class ExtrasSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Extras Settings';
		rpcTitle = 'Extras Settings Menu';

		// Camera Movement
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

		// Pause button opacity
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

		super();
	}
}
