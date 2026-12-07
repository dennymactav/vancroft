import 'package:flutter/material.dart';
import 'package:vancroft/utilities/responsvie.dart';

class PackageServices extends StatelessWidget {
  const PackageServices({super.key});

  Widget listtile(BuildContext context, title, {IconData? icon}) {
    final responsive = ResponsiveSize(context);
    return Container(
      //  width: 100,
      height: 20,
      margin: EdgeInsetsGeometry.symmetric(horizontal: 5),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // minLeadingWidth: 10,
          Text(title, style: TextStyle(fontFamily: 'sen')),
          SizedBox(width: responsive.responsiveWidth(8)),
          Icon(icon, color: Colors.orange),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final responsive = ResponsiveSize(context);

    return SizedBox(
      // margin: EdgeInsets.symmetric(horizontal: 5),
      height: responsive.heightPercentage(5),
      child: Row(
        //mainAxisAlignment: MainAxisAlignment.spaceBetween,
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        // mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // SizedBox(width: responsive.responsiveWidth(10)),
          listtile(context, '4.7', icon: Icons.star_outline),
          listtile(context, 'Free', icon: Icons.local_shipping_rounded),
          listtile(context, '20 Min', icon: Icons.history_rounded),
          //  SizedBox(width: responsive.responsiveWidth(40)),
        ],
      ),
    );
  }
}
