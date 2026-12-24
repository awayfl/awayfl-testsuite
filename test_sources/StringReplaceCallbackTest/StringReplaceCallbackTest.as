package {
    import flash.display.Sprite;

    // SimpleGUI label formatting: unmatched regex capture group is "" in FP, undefined in avm2.
    public class StringReplaceCallbackTest extends Sprite {
        public function StringReplaceCallbackTest() {
            var s1:String = "Generate Fractal Tree".replace(/([a-z])([A-Z])|(^.)/g, function():String {
                var a:Array = arguments;
                return "[" + typeof(a[1]) + ":" + a[1] + "|" + typeof(a[2]) + ":" + a[2] + "|" + typeof(a[3]) + ":" + a[3] + "]";
            });
            trace("s1=" + s1);

            var s2:String = "abc".replace(/(x)?(b)/g, function(m:String, g1:*, g2:*, idx:int, str:String):String {
                return (g1 === "") + ":" + (g1 === undefined) + ":" + g1 + g2;
            });
            trace("s2=" + s2);
            trace("DONE");
        }
    }
}
