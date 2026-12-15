package options;

import options.Option;

class FontsSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Customize Font';
		rpcTitle = 'Customize Font Menu';

		var previousFontStyle:String = ClientPrefs.data.fontStyle;
		var fontOption:Option = new Option('Font Style',
			'Changes the global TrueType font used by C-Slice.',
			'fontStyle',
			STRING,
			['VCR', 'PhantomMuff']);
		fontOption.onChange = function()
		{
			var selectedFontStyle:String = ClientPrefs.data.fontStyle;
			if (selectedFontStyle != previousFontStyle)
			{
				Paths.refreshGlobalFont(previousFontStyle);
				previousFontStyle = selectedFontStyle;
			}
		};
		addOption(fontOption);

		super();
	}
}
