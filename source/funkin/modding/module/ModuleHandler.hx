package funkin.modding.module;

#if HSCRIPT_ALLOWED
import funkin.data.scripts.HScript;
#end

/**
 * Psych adapter for the official V-Slice ModuleHandler API.
 * Unlike official Funkin this stores SScript class proxies, not Polymod classes.
 */
class ModuleHandler
{
	#if HSCRIPT_ALLOWED
	static var moduleCache:Map<String, VSliceModuleRef> = new Map<String, VSliceModuleRef>();

	public static function registerScriptModule(script:HScript, className:String, moduleId:String):Void
	{
		if (script == null || className == null || moduleId == null || moduleId.length == 0) return;
		moduleCache.set(moduleId, new VSliceModuleRef(script, className, moduleId));
	}

	public static function getModule(moduleId:String):Dynamic
	{
		return moduleCache.get(moduleId);
	}

	public static function activateModule(moduleId:String):Void
	{
		var module:VSliceModuleRef = moduleCache.get(moduleId);
		if (module != null) module.setActive(true);
	}

	public static function deactivateModule(moduleId:String):Void
	{
		var module:VSliceModuleRef = moduleCache.get(moduleId);
		if (module != null) module.setActive(false);
	}

	public static function clear():Void
	{
		moduleCache.clear();
	}

	public static function dispatch(functionName:String, ?args:Array<Dynamic>):Void
	{
		if (args == null) args = [];
		var ordered:Array<VSliceModuleRef> = [];
		for (module in moduleCache)
			if (module != null) ordered.push(module);
		ordered.sort(function(a:VSliceModuleRef, b:VSliceModuleRef):Int
		{
			var priorityDifference:Int = a.getPriority() - b.getPriority();
			if (priorityDifference != 0) return priorityDifference;
			if (a.getModuleId() < b.getModuleId()) return -1;
			if (a.getModuleId() > b.getModuleId()) return 1;
			return 0;
		});
		for (module in ordered)
			if (module.isActive()) module.dispatch(functionName, args);
	}
	#else
	public static function getModule(moduleId:String):Dynamic return null;
	public static function activateModule(moduleId:String):Void {}
	public static function deactivateModule(moduleId:String):Void {}
	public static function clear():Void {}
	public static function dispatch(functionName:String, ?args:Array<Dynamic>):Void {}
	#end
}

#if HSCRIPT_ALLOWED
class VSliceModuleRef
{
	var script:HScript;
	var className:String;
	var moduleId:String;
	var scriptClass:Dynamic;
	var baseObject:Dynamic;

	public function new(script:HScript, className:String, moduleId:String)
	{
		this.script = script;
		this.className = className;
		this.moduleId = moduleId;
		this.scriptClass = script.getScriptClass(className);
		this.baseObject = scriptClass != null ? Reflect.field(scriptClass, 'superClass') : null;
	}

	public function isActive():Bool
	{
		return baseObject == null || Reflect.field(baseObject, 'active') != false;
	}

	public function setActive(value:Bool):Void
	{
		if (baseObject != null) Reflect.setProperty(baseObject, 'active', value);
	}

	public function getPriority():Int
	{
		var value:Dynamic = baseObject != null ? Reflect.field(baseObject, 'priority') : null;
		return value == null ? 1000 : Std.int(value);
	}

	public function getModuleId():String
	{
		return moduleId;
	}

	/** Called from .hxc code such as ModuleHandler.getModule(id).scriptCall(...). */
	public function scriptCall(functionName:String, ?args:Array<Dynamic>):Dynamic
	{
		if (args == null) args = [];
		if (!hasFunction(functionName)) return null;
		try
		{
			return script.callClassFunction(functionName, args, className);
		}
		catch (e:Dynamic)
		{
			trace('V-Slice module ' + moduleId + '.' + functionName + ' failed: ' + e);
		}
		return null;
	}

	public function dispatch(functionName:String, args:Array<Dynamic>):Void
	{
		if (!hasFunction(functionName)) return;
		var callArgs:Array<Dynamic> = args == null ? [] : args.copy();
		var fn:Dynamic = scriptClass.listFunctions().get(functionName);
		if (fn != null && fn.args != null && callArgs.length > fn.args.length)
			callArgs = callArgs.slice(0, fn.args.length);
		scriptCall(functionName, callArgs);
	}

	function hasFunction(functionName:String):Bool
	{
		if (scriptClass == null || functionName == null) return false;
		var functions:Dynamic = scriptClass.listFunctions();
		return functions != null && functions.exists(functionName);
	}
}
#end
