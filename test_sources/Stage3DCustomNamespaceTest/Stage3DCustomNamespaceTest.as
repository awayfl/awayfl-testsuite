package {
    import flash.display.Sprite;

    public class Stage3DCustomNamespaceTest extends Sprite {
        public function Stage3DCustomNamespaceTest() {
            var h:NsHelper = new NsHelper(10, 20);
            trace("ctor=" + h.sum());
            h.update(30, 40);
            trace("upd=" + h.sum());

            var sv:Vector.<String> = new <String>["a", "c"];
            sv.insertAt(1, "b");
            sv.insertAt(-1, "x");
            trace("sv_ins=" + sv.join(","));
            var sr:* = sv.removeAt(1);
            trace("sv_rem=" + sr + ":" + sv.join(","));

            var iv:Vector.<int> = new <int>[1, 3];
            iv.insertAt(1, 2);
            var ir:* = iv.removeAt(0);
            trace("iv=" + ir + ":" + iv.join(","));

            var nv:Vector.<Number> = new <Number>[1.5, 3.5];
            nv.insertAt(1, 2.5);
            var nr:* = nv.removeAt(2);
            trace("nv=" + nr + ":" + nv.join(","));

            var arr:Array = ["p", "r"];
            arr.insertAt(1, "q");
            var ar:* = arr.removeAt(0);
            trace("arr=" + ar + ":" + arr.join(","));
            trace("DONE");
        }
    }
}

namespace test_internal = "test:internal";

class NsHelper {
    private var _a:int;
    private var _b:int;

    public function NsHelper(a:int, b:int) {
        test_internal::setTo(a, b);
    }

    public function update(a:int, b:int):void {
        test_internal::setTo(a, b);
    }

    test_internal function setTo(a:int, b:int):void {
        _a = a;
        _b = b;
    }

    public function sum():int {
        return _a + _b;
    }
}
