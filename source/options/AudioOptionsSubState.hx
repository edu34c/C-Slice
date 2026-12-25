package options;

import options.Option;

class AudioOptionsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Audio Options';
		rpcTitle = 'Audio Options Menu';

		var fadeAudioOption:Option = new Option('Fade Audio',
			'Only affects pausing and resuming gameplay.',
			'fadeAudio',
			BOOL);
		addOption(fadeAudioOption);

		super();
	}
}
