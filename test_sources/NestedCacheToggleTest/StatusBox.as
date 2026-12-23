package
{
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.text.TextField;
   import flash.text.TextFormat;

   /**
    * One labelled row with a pass/fail status.
    */
   public class StatusBox extends Sprite
   {
      public var caseId:String;
      public var passed:Boolean = false;
      public var compared:Boolean = false;

      private var _fill:Shape;
      private var _status:TextField;

      public function StatusBox(id:String, title:String)
      {
         caseId = id;

         _fill = new Shape();
         paint(0x3a3a3a);
         addChild(_fill);

         var t:TextField = makeText(title, 13, 0xffffff, 10, 8, 330, 24);
         addChild(t);

         _status = makeText("wait", 13, 0xffff99, 10, 36, 330, 28);
         _status.name = "status";
         addChild(_status);
      }

      public function setRunning():void
      {
         compared = false;
         passed = false;
         paint(0x7a2a2a);
         _status.textColor = 0xffdddd;
         _status.text = "running";
      }

      public function setPassed(detail:String):void
      {
         compared = true;
         passed = true;
         paint(0x1a6a2a);
         _status.textColor = 0x88ff88;
         _status.text = "PASS  " + detail;
         trace("[PASS] " + caseId + " " + detail);
      }

      public function setFailed(detail:String):void
      {
         compared = true;
         passed = false;
         paint(0x8a1a1a);
         _status.textColor = 0xff8888;
         var line:String = "FAIL  " + detail;
         if (line.length > 48)
            line = line.substr(0, 48);
         _status.text = line;
         trace("[FAIL] " + caseId + " " + detail);
      }

      private function paint(color:uint):void
      {
         _fill.graphics.clear();
         _fill.graphics.beginFill(color);
         _fill.graphics.drawRoundRect(0, 0, 350, 80, 10, 10);
         _fill.graphics.endFill();
      }

      private function makeText(text:String, size:int, color:uint, x:Number, y:Number, w:Number, h:Number):TextField
      {
         var tf:TextField = new TextField();
         tf.defaultTextFormat = new TextFormat("_sans", size, color, true);
         tf.text = text;
         tf.x = x;
         tf.y = y;
         tf.width = w;
         tf.height = h;
         tf.selectable = false;
         tf.mouseEnabled = false;
         return tf;
      }
   }
}
