package funkin.states.editors;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;

import haxe.io.Path;

#if sys
import sys.FileSystem;
#end

import lime.ui.FileDialog;
import lime.ui.FileDialogType;

import funkin.data.objects.Alphabet;
import funkin.data.backend.ChartConverter;

class ChartConverterState extends MusicBeatState
{
	static inline var ROWS:Int = 11;
	static inline var ROW_H:Int = 40;

	var sources:Array<String> = [
		'FNF_LEGACY',
		'FNF_LEGACY_PSYCH',
		'FNF_PSYCH_V1',
		'FNF_VSLICE',
		'FNF_LEGACY_NMV',
		'FNF_KADE',
		'FNF_LEGACY_FPS_PLUS'
	];

	var mode:Int = 0;

	var grpMenu:FlxTypedGroup<Alphabet>;
	var curSelected:Int = 0;
	var descBox:FlxSprite;
	var descText:FlxText;

	var rootDir:String;
	var curDir:String;
	var names:Array<String> = [];
	var dirFlags:Array<Bool> = [];
	var offset:Int = 0;
	var browserSel:Int = 0;
	var grpRows:FlxTypedGroup<FlxText>;
	var headerText:FlxText;
	var pathText:FlxText;

	override function create()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Converter", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));

		switch (ClientPrefs.data.themes) {
			case 'Base Game':
				bg.color = 0xFF353535;

			case 'Knot Engine':
				bg.color = 0xFF000035;
		}

		bg.screenCenter();
		add(bg);

		if (ClientPrefs.data.lowQuality == false)
		{
			var grid = new FlxBackdrop(FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x33FFFFFF, 0x0));
			grid.velocity.set(40, 40);
			grid.scrollFactor.set(0, 0);
			grid.alpha = 0;
			FlxTween.tween(grid, {alpha: 1}, 0.5, {ease: FlxEase.quadOut});
			add(grid);
		}

		rootDir = ChartConverter.getRootDir();
		grpMenu = new FlxTypedGroup<Alphabet>();
		add(grpMenu);

		for (i in 0...sources.length) {
			var item:Alphabet = new Alphabet(90, 320, 'From ' + ChartConverter.prettyName(sources[i]), true);
			item.isMenuItem = true;
			item.targetY = i - curSelected;
			grpMenu.add(item);
			item.snapToPosition();
		}

		descBox = new FlxSprite(0, FlxG.height - 100).makeGraphic(FlxG.width, 100, FlxColor.BLACK);
		descBox.alpha = 0.6;
		add(descBox);

		descText = new FlxText(descBox.x + 20, descBox.y + 12, FlxG.width - 40, '', 24);
		descText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER);
		add(descText);

		headerText = new FlxText(40, 14, FlxG.width - 200, '', 28);
		headerText.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT);
		headerText.visible = false;
		add(headerText);

		pathText = new FlxText(40, 52, FlxG.width - 80, '', 18);
		pathText.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.GRAY, LEFT);
		pathText.visible = false;
		add(pathText);

		grpRows = new FlxTypedGroup<FlxText>();
		add(grpRows);

		if (sources.length < 1)
			descText.text = ChartConverter.targetAvailable() ? 'No source chart formats found.' : 'Knot Engine chart format is unavailable.';
		else
			changeSelection(0);

		#if mobile
		addTouchPad('UP_DOWN', 'A_B');
		#end

		super.create();
	}

	function changeSelection(change:Int)
	{
		if (sources.length < 1)
			return;

		curSelected += change;

		if (curSelected < 0)
			curSelected = sources.length - 1;
		if (curSelected >= sources.length)
			curSelected = 0;

		var bullShit:Int = 0;
		for (item in grpMenu.members) {
			item.targetY = bullShit - curSelected;
			bullShit++;

			item.alpha = 0.6;
			// item.setGraphicSize(Std.int(item.width * 0.8));

			if (item.targetY == 0)
				item.alpha = 1;
				// item.setGraphicSize(Std.int(item.width));
		}

		descText.color = FlxColor.WHITE;
		descText.text = ChartConverter.describe(sources[curSelected]);

		if (change != 0)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	function setMode(m:Int)
	{
		mode = m;
		var menu:Bool = (m == 0);

		for (item in grpMenu.members)
			item.visible = menu;

		headerText.visible = pathText.visible = !menu;
		grpRows.visible = !menu;
		if (menu)
			grpRows.clear();
	}

	function openPicker()
	{
		if (sources.length < 1)
			return;

		FlxG.sound.play(Paths.sound('confirmMenu'));

		var opened:Bool = false;
		try
		{
			var dialog:FileDialog = new FileDialog();
			dialog.onSelect.add(function(path:String) finishConvert(path));
			dialog.onCancel.add(function()
			{
				descText.color = FlxColor.GRAY;
				descText.text = 'No file selected.';
			});
			opened = dialog.browse(FileDialogType.OPEN, null, null, 'Select a chart file');
		}
		catch (e:Dynamic) {}

		if (!opened)
			openBrowser();
	}

	function finishConvert(path:String)
	{
		var res = ChartConverter.convert(sources[curSelected], path);
		setMode(0);
		changeSelection(0);
		descText.color = res.success ? FlxColor.LIME : FlxColor.RED;
		descText.text = res.message;
		FlxG.sound.play(Paths.sound(res.success ? 'confirmMenu' : 'cancelMenu'));
	}

	function openBrowser()
	{
		if (sources.length < 1)
			return;

		FlxG.sound.play(Paths.sound('confirmMenu'));
		headerText.text = 'SELECT A ' + ChartConverter.prettyName(sources[curSelected]).toUpperCase() + ' CHART';
		setMode(1);
		loadDir(rootDir);
	}

	function loadDir(dir:String)
	{
		#if sys
		var dirs:Array<String> = [];
		var files:Array<String> = [];

		try {
			for (f in FileSystem.readDirectory(dir))
			{
				if (f.startsWith('.'))
					continue;
				var full:String = Path.join([dir, f]);
				if (FileSystem.isDirectory(full))
					dirs.push(f);
				else if (isChartFile(f))
					files.push(f);
			}
		} catch (e:Dynamic) {
			descText.color = FlxColor.RED;
			descText.text = "Can't open this folder.\nCheck the storage permission.";
			return;
		}

		dirs.sort(function(a, b) return (a.toLowerCase() < b.toLowerCase()) ? -1 : 1);
		files.sort(function(a, b) return (a.toLowerCase() < b.toLowerCase()) ? -1 : 1);

		curDir = Path.addTrailingSlash(dir);
		names = dirs.concat(files);
		dirFlags = [for (i in 0...names.length) i < dirs.length];
		offset = 0;
		browserSel = 0;

		pathText.text = curDir;
		descText.color = FlxColor.WHITE;
		descText.text = 'A: open folder / convert chart     B: back';
		drawRows();
		#end
	}

	function isChartFile(name:String):Bool
	{
		var ext:String = Path.extension(name).toLowerCase();
		return ext == 'json' || ext == 'sm' || ext == 'ssc' || ext == 'chart' || ext == 'ini';
	}

	function drawRows()
	{
		grpRows.clear();
		for (i in 0...ROWS) {
			var idx:Int = offset + i;
			if (idx >= names.length)
				break;

			var label:String = (dirFlags[idx] ? '[+] ' : '    ') + names[idx];
			var row:FlxText = new FlxText(40, 90 + i * ROW_H, FlxG.width - 80, label, 24);
			row.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT);
			row.color = dirFlags[idx] ? FlxColor.YELLOW : (idx == browserSel ? FlxColor.WHITE : FlxColor.GRAY);
			if (idx == browserSel)
				row.borderStyle = OUTLINE;
			grpRows.add(row);
		}
	}

	function moveBrowserSel(change:Int)
	{
		if (names.length < 1)
			return;
		browserSel = Std.int(Math.max(0, Math.min(names.length - 1, browserSel + change)));
		if (browserSel < offset)
			offset = browserSel;
		if (browserSel >= offset + ROWS)
			offset = browserSel - ROWS + 1;
		drawRows();
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	function activate(idx:Int)
	{
		if (idx < 0 || idx >= names.length)
			return;

		var path:String = Path.join([curDir, names[idx]]);
		if (dirFlags[idx]) {
			FlxG.sound.play(Paths.sound('scrollMenu'));
			loadDir(path);
			return;
		}

		finishConvert(path);
	}

	function goBack()
	{
		if (mode == 0)
		{
			MusicBeatState.switchState(new MasterEditorMenu());
			return;
		}

		var parent:String = Path.addTrailingSlash(Path.directory(Path.removeTrailingSlashes(curDir)));
		if (curDir == rootDir || parent.length < 1 || parent == curDir)
		{
			setMode(0);
			changeSelection(0);
		}
		else
			loadDir(parent);
	}

	override function update(elapsed:Float)
	{
		if (mode == 0) {
			if (controls.UI_UP_P)
				changeSelection(-1);
			if (controls.UI_DOWN_P)
				changeSelection(1);

			if (controls.ACCEPT)
				openPicker();
			if (controls.BACK)
				goBack();
		} else {
			if (controls.UI_UP_P)
				moveBrowserSel(-1);
			if (controls.UI_DOWN_P)
				moveBrowserSel(1);

			if (controls.ACCEPT)
				activate(browserSel);
			if (controls.BACK)
				goBack();
		}

		super.update(elapsed);
	}
}
