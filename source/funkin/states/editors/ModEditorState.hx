package funkin.states.editors;

#if MODS_ALLOWED
import funkin.data.backend.Mods;
import funkin.states.MainMenuState;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.addons.ui.FlxInputText;

import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

/**
 * In-game Mod editor.
 *
 * It intentionally edits text files instead of trying to replace a full IDE:
 * scripts, JSON, TXT, XML and shader files can be opened, edited and saved
 * without leaving the engine. F5 returns to the game with the selected Mod
 * loaded for a quick test pass.
 */
class ModEditorState extends MusicBeatState
{
	static final EDITABLE_EXTENSIONS:Array<String> = [
		'.lua', '.hx', '.hscript', '.hxs', '.json', '.txt', '.xml', '.frag', '.vert', '.ini'
	];

	var modDirectories:Array<String> = [];
	var files:Array<String> = [];
	var selectedMod:Int = 0;
	var selectedFile:Int = 0;
	var fileTexts:FlxTypedGroup<FlxText>;
	var titleText:FlxText;
	var statusText:FlxText;
	var editor:FlxInputText;
	var modNameInput:FlxInputText;
	var createHint:FlxText;
	var creatingMod:Bool = false;
	var promptMode:String = null;
	var currentPath:String = null;
	var dirty:Bool = false;

	override function create():Void
	{
		FlxG.camera.bgColor = 0xFF101018;

		var header:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 48, 0xFF24243A);
		add(header);

		titleText = new FlxText(16, 10, FlxG.width - 32, 'KNOTENGINE MOD EDITOR', 24);
		titleText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, LEFT);
		add(titleText);

		var listPanel:FlxSprite = new FlxSprite(0, 48).makeGraphic(330, FlxG.height - 92, 0xFF181824);
		add(listPanel);
		var editorPanel:FlxSprite = new FlxSprite(330, 48).makeGraphic(FlxG.width - 330, FlxG.height - 92, 0xFF20202C);
		add(editorPanel);

		fileTexts = new FlxTypedGroup<FlxText>();
		add(fileTexts);

		editor = new FlxInputText(350, 62, FlxG.width - 375, '', 14, FlxColor.WHITE, 0xFF2A2A38);
		editor.lines = 34;
		editor.callback = function(text:String, action:String)
		{
			if (action == FlxInputText.INPUT_ACTION || action == FlxInputText.PASTE_ACTION || action == FlxInputText.CUT_ACTION)
				dirty = true;
		};
		add(editor);

		statusText = new FlxText(12, FlxG.height - 38, FlxG.width - 24, '', 16);
		statusText.setFormat(Paths.font('vcr.ttf'), 16, FlxColor.WHITE, LEFT);
		add(statusText);

		createHint = new FlxText(350, 100, FlxG.width - 375, 'Enter a name, then press ENTER to create a new Mod.', 20);
		createHint.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, LEFT);
		createHint.visible = false;
		add(createHint);

		modNameInput = new FlxInputText(350, 145, FlxG.width - 375, 'my-mod', 20, FlxColor.WHITE, 0xFF2A2A38);
		modNameInput.visible = false;
		add(modNameInput);

		loadMods();
		if (modDirectories.length > 0)
			loadFiles();
		else
			showCreatePrompt();

		#if mobile
		addTouchPad('UP_DOWN', 'A_B');
		#end
		super.create();
	}

	override function update(elapsed:Float):Void
	{
		if (controls.BACK)
		{
			if (modNameInput != null && modNameInput.hasFocus)
			{
				modNameInput.hasFocus = false;
				return;
			}
			if (promptMode != null)
			{
				closePrompt();
				return;
			}
			if (dirty)
				saveFile();
			MusicBeatState.switchState(new MasterEditorMenu());
			return;
		}

		if (!editor.hasFocus && !creatingMod)
		{
			if (FlxG.keys.justPressed.M)
				showCreatePrompt();
			else if (FlxG.keys.justPressed.N)
				showOperationPrompt('createFile', 'new-file.txt', 'New file path (example: scripts/main.lua):');
			else if (FlxG.keys.justPressed.F)
				showOperationPrompt('createFolder', 'new-folder', 'New folder path:');
			else if (FlxG.keys.justPressed.R)
				showOperationPrompt(FlxG.keys.pressed.SHIFT ? 'renameFolder' : 'renameFile', selectedName(),
					FlxG.keys.pressed.SHIFT ? 'Rename selected file folder:' : 'Rename selected file:');
			else if (FlxG.keys.justPressed.DELETE)
				deleteSelected(FlxG.keys.pressed.SHIFT);
		}

		if (controls.UI_LEFT_P)
		{
			changeMod(-1);
			editor.hasFocus = false;
		}
		else if (controls.UI_RIGHT_P)
		{
			changeMod(1);
			editor.hasFocus = false;
		}
		else if (!editor.hasFocus && controls.UI_UP_P)
		{
			changeFile(-1);
		}
		else if (!editor.hasFocus && controls.UI_DOWN_P)
		{
			changeFile(1);
		}

		if (controls.ACCEPT && !editor.hasFocus)
		{
			if ((creatingMod || promptMode != null) && modNameInput != null)
			{
				modNameInput.hasFocus = true;
				setStatus(creatingMod ? 'Type a Mod name and press ENTER to create it.' : 'Type a value and press ENTER to confirm.');
			}
			else
			{
				editor.hasFocus = true;
				setStatus('Editing ' + currentPath + ' | CTRL+S save | ESC close editor');
			}
		}

		if (creatingMod && modNameInput != null && modNameInput.hasFocus
			&& FlxG.keys.justPressed.ENTER)
			createMod(modNameInput.text);
		else if (promptMode != null && modNameInput != null && modNameInput.hasFocus
			&& FlxG.keys.justPressed.ENTER)
			applyPrompt(modNameInput.text);

		if (FlxG.keys.justPressed.S && FlxG.keys.pressed.CONTROL)
			saveFile();

		if (FlxG.keys.justPressed.F5)
			testPlay();

		super.update(elapsed);
	}

	function loadMods():Void
	{
		modDirectories = Mods.getModDirectories();
		modDirectories.sort(function(a:String, b:String):Int return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var current:Int = modDirectories.indexOf(Mods.currentModDirectory);
			if (current >= 0)
				selectedMod = current;
		}
	}

	function showCreatePrompt():Void
	{
		creatingMod = true;
		promptMode = null;
		fileTexts.visible = false;
		editor.visible = false;
		createHint.visible = true;
		modNameInput.visible = true;
		setStatus('No Mods found. Press ENTER, enter a name, then press ENTER again.');
	}

	function showOperationPrompt(mode:String, value:String, message:String):Void
	{
		if (modDirectories.length < 1)
			return;
		promptMode = mode;
		createHint.text = message;
		createHint.visible = true;
		fileTexts.visible = false;
		editor.visible = false;
		modNameInput.visible = true;
		modNameInput.text = value == null ? '' : value;
		modNameInput.hasFocus = false;
		setStatus('Press ENTER to confirm, BACK to cancel.');
	}

	function closePrompt():Void
	{
		promptMode = null;
		createHint.visible = false;
		modNameInput.visible = false;
		fileTexts.visible = true;
		editor.visible = true;
	}

	function selectedName():String
	{
		if (files.length < 1)
			return '';
		if (FlxG.keys.pressed.SHIFT)
		{
			var folder:String = Path.directory(currentPath);
			return folder == Paths.mods(modDirectories[selectedMod]) ? '' : Path.withoutDirectory(folder);
		}
		return Path.withoutDirectory(files[selectedFile]);
	}

	function applyPrompt(rawValue:String):Void
	{
		var value:String = StringTools.trim(rawValue == null ? '' : rawValue);
		if (value.length < 1)
		{
			setStatus('Name cannot be empty.');
			return;
		}

		try
		{
			var root:String = Paths.mods(modDirectories[selectedMod]);
			switch (promptMode)
			{
				case 'createFile':
					var relativeFile:String = safeRelativePath(value);
					if (Path.extension(relativeFile).length < 1)
						relativeFile += '.txt';
					var filePath:String = Path.join([root, relativeFile]);
					createDirectory(Path.directory(filePath));
					if (!FileSystem.exists(filePath))
						File.saveContent(filePath, '');
					setStatus('Created file ' + relativeFile);
				case 'createFolder':
					var relativeFolder:String = safeRelativePath(value);
					createDirectory(Path.join([root, relativeFolder]));
					setStatus('Created folder ' + relativeFolder);
				case 'renameFile':
					if (currentPath == null) throw 'No file selected.';
					var newFile:String = sanitizeName(value);
					if (Path.extension(newFile).length < 1)
						newFile += Path.extension(currentPath).length > 0 ? '.' + Path.extension(currentPath) : '.txt';
					FileSystem.rename(currentPath, Path.join([Path.directory(currentPath), newFile]));
					setStatus('Renamed file to ' + newFile);
				case 'renameFolder':
					var oldFolder:String = Path.directory(currentPath);
					if (oldFolder == root) throw 'The Mod root folder cannot be renamed.';
					FileSystem.rename(oldFolder, Path.join([Path.directory(oldFolder), sanitizeName(value)]));
					setStatus('Renamed folder to ' + sanitizeName(value));
			}
			closePrompt();
			loadFiles();
		}
		catch (error:Dynamic)
		{
			setStatus('Operation failed: ' + error);
		}
	}

	function deleteSelected(folder:Bool):Void
	{
		if (files.length < 1 || currentPath == null)
			return;
		try
		{
			var root:String = Paths.mods(modDirectories[selectedMod]);
			var target:String = folder ? Path.directory(currentPath) : currentPath;
			if (target == root)
			{
				setStatus('The Mod root folder cannot be deleted.');
				return;
			}
			if (folder)
				deleteDirectoryRecursive(target);
			else
				FileSystem.deleteFile(target);
			loadFiles();
			setStatus('Deleted ' + (folder ? 'folder.' : 'file.'));
		}
		catch (error:Dynamic)
		{
			setStatus('Delete failed: ' + error);
		}
	}

	function deleteDirectoryRecursive(directory:String):Void
	{
		for (entry in FileSystem.readDirectory(directory))
		{
			var full:String = Path.join([directory, entry]);
			if (FileSystem.isDirectory(full))
				deleteDirectoryRecursive(full);
			else
				FileSystem.deleteFile(full);
		}
		FileSystem.deleteDirectory(directory);
	}

	function sanitizeName(value:String):String
	{
		var name:String = new EReg('[^A-Za-z0-9_.-]', 'g').replace(value, '-');
		return name.length > 0 ? name : 'untitled';
	}

	function safeRelativePath(value:String):String
	{
		var output:Array<String> = [];
		for (part in StringTools.replace(value, '\\', '/').split('/'))
		{
			var clean:String = sanitizeName(StringTools.trim(part));
			if (clean.length > 0 && clean != '.' && clean != '..')
				output.push(clean);
		}
		return output.join('/');
	}

	function createMod(rawName:String):Void
	{
		var name:String = rawName == null ? '' : StringTools.trim(rawName).toLowerCase();
		name = new EReg('[^A-Za-z0-9_-]', 'g').replace(name, '-');
		while (name.indexOf('--') >= 0)
			name = StringTools.replace(name, '--', '-');
		if (name.length < 1)
		{
			setStatus('Invalid Mod name. Use letters, numbers, hyphens or underscores.');
			return;
		}

		var root:String = Paths.mods(name);
		try
		{
			createDirectory(root);
			for (folder in ['data', 'images', 'songs', 'scripts', 'stages', 'weeks', 'sounds', 'music', 'shaders', 'fonts', 'videos'])
				createDirectory(Path.join([root, folder]));

			var pack:String = '{\n'
				+ '  "name": "' + name + '",\n'
				+ '  "description": "A Knot Engine Mod",\n'
				+ '  "runsGlobally": false\n'
				+ '}\n';
			File.saveContent(Path.join([root, 'pack.json']), pack);
			File.saveContent(Path.join([root, 'README.txt']),
				'Put your Mod files in images/, songs/, data/, scripts/ and other folders.\n');

			Mods.updatedOnState = false;
			Mods.currentModDirectory = name;
			loadMods();
			selectedMod = modDirectories.indexOf(name);
			createHint.visible = false;
			modNameInput.visible = false;
			creatingMod = false;
			fileTexts.visible = true;
			editor.visible = true;
			loadFiles();
			setStatus('Created Mod "' + name + '". Add files to its folders or create them in the editor.');
		}
		catch (error:Dynamic)
		{
			setStatus('Could not create Mod: ' + error);
		}
	}

	function createDirectory(path:String):Void
	{
		if (FileSystem.exists(path))
			return;
		var parent:String = Path.directory(path);
		if (parent != null && parent.length > 0 && parent != path)
			createDirectory(parent);
		if (!FileSystem.exists(path))
			FileSystem.createDirectory(path);
	}

	function loadFiles():Void
	{
		files = [];
		var root:String = Paths.mods(modDirectories[selectedMod]);
		collectFiles(root, root);
		files.sort(function(a:String, b:String):Int return a.toLowerCase() < b.toLowerCase() ? -1 : 1);
		selectedFile = 0;
		refreshFileList();
		if (files.length > 0)
			openFile();
		else
			setStatus('No editable files in ' + modDirectories[selectedMod]);
	}

	function collectFiles(root:String, directory:String):Void
	{
		for (entry in FileSystem.readDirectory(directory))
		{
			var full:String = Path.join([directory, entry]);
			if (FileSystem.isDirectory(full))
				collectFiles(root, full);
			else
			{
				var extension:String = Path.extension(entry).toLowerCase();
				if (EDITABLE_EXTENSIONS.indexOf('.' + extension) >= 0)
					files.push(full.substr(root.length + 1));
			}
		}
	}

	function refreshFileList():Void
	{
		fileTexts.clear();
		for (i in 0...files.length)
		{
			var item:FlxText = new FlxText(12, 60 + i * 24, 300, files[i], 14);
			item.color = i == selectedFile ? FlxColor.YELLOW : FlxColor.WHITE;
			item.alpha = i == selectedFile ? 1 : 0.7;
			fileTexts.add(item);
		}
		titleText.text = 'KNOTENGINE MOD EDITOR  |  ' + modDirectories[selectedMod] + '  (' + files.length + ' files)';
	}

	function openFile():Void
	{
		if (files.length < 1)
			return;
		currentPath = Path.join([Paths.mods(modDirectories[selectedMod]), files[selectedFile]]);
		try
		{
			editor.text = File.getContent(currentPath);
			editor.caretIndex = editor.text.length;
			editor.hasFocus = false;
			dirty = false;
			setStatus('Opened ' + files[selectedFile] + ' | ENTER edit | CTRL+S save | F5 test play');
		}
		catch (error:Dynamic)
		{
			setStatus('Could not open file: ' + error);
		}
	}

	function saveFile():Void
	{
		if (currentPath == null)
			return;
		try
		{
			File.saveContent(currentPath, editor.text);
			dirty = false;
			setStatus('Saved ' + files[selectedFile]);
		}
		catch (error:Dynamic)
		{
			setStatus('Could not save file: ' + error);
		}
	}

	function changeMod(change:Int):Void
	{
		if (modDirectories.length < 1)
			return;
		if (dirty)
			saveFile();
		selectedMod = (selectedMod + change + modDirectories.length) % modDirectories.length;
		Mods.currentModDirectory = modDirectories[selectedMod];
		loadFiles();
	}

	function changeFile(change:Int):Void
	{
		if (files.length < 1)
			return;
		if (dirty)
			saveFile();
		selectedFile = (selectedFile + change + files.length) % files.length;
		refreshFileList();
		openFile();
	}

	function testPlay():Void
	{
		if (dirty)
			saveFile();
		Mods.currentModDirectory = modDirectories[selectedMod];
		Mods.updatedOnState = false;
		Mods.pushGlobalMods();
		setStatus('Loading ' + Mods.currentModDirectory + ' for test play...');
		MusicBeatState.switchState(new MainMenuState());
	}

	function setStatus(message:String):Void
	{
		statusText.text = message;
	}
}
#end
