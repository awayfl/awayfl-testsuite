package {
    import flash.display.Sprite;
    import flash.utils.getDefinitionByName;

    // Away3D examples fail with #1065 when flash.display.Shader is missing.
    public class Stage3DShaderClassTest extends Sprite {
        public function Stage3DShaderClassTest() {
            var names:Array = ["flash.display.Shader", "flash.display.ShaderJob", "flash.filters.ShaderFilter"];
            for (var i:int = 0; i < names.length; i++) {
                try {
                    var c:Class = getDefinitionByName(names[i]) as Class;
                    trace(names[i] + " defined=" + (c != null));
                } catch (e:Error) {
                    trace(names[i] + " error=" + e.errorID);
                }
            }
            trace("DONE");
        }
    }
}
