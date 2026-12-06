package options;
import options.Option;

class VSliceSubState extends BaseOptionsMenu {
    public function new() {
        title = Language.getPhrase("vslice_menu","V-Slice settings");
        rpcTitle = "V-Slice settings menu";

		var option:Option = new Option('Naughtyness',
			'If disabled, some "raunchy content" (such as swearing, etc.) will be disabled',
			'vsliceNaughtyness',
			BOOL);
		addOption(option);

		var option:Option = new Option('Use results screen',
			'If disabled will skip showing the result screen',
			'vsliceResults',
			BOOL);
		addOption(option);

		var option:Option = new Option('Smooth health bar',
			'If enabled makes health bar move more smoothly',
			'vsliceSmoothBar',
			BOOL,);
		addOption(option);

		// var option:Option = new Option('Strict combo break',
		// 	'If enabled makes health bar move more smoothly',
		// 	'vsliceSmoothBar',
		// 	BOOL,);
		// addOption(option);

		var option:Option = new Option('Use legacy bar',
			'Makes health bar and score text much simpler',
			'vsliceLegacyBar',
			BOOL,);
		addOption(option);
		var characterHealthColorsOption:Option = new Option('Use Character Health Colors',
			'Restores the characters\' health bar colors while Use legacy bar is enabled',
			'useCharacterHealthColors',
			BOOL);
		characterHealthColorsOption.enabled = ClientPrefs.data.vsliceLegacyBar;
		addOption(characterHealthColorsOption);
		option.onChange = function() {
			characterHealthColorsOption.enabled = ClientPrefs.data.vsliceLegacyBar;
			refreshOptionStates();
		};
		var option:Option = new Option('Special freeplay cards',
			'If disabled will force every character to use BF\'s card (including pico)',
			'vsliceSpecialCards',
			BOOL);
		addOption(option);
        super();
    }
}