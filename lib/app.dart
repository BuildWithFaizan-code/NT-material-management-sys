import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'design/app_colors.dart';
import 'design/app_theme.dart';
import 'design/web_scroll_behavior.dart';
import 'layout/app_shell.dart';
import 'pages/head_master_page.dart';
import 'pages/login_page.dart';
import 'pages/sub_department_master_page.dart';
import 'services/auth_service.dart';
import 'state/layout_state.dart';
import 'state/status_state.dart';

class App extends StatelessWidget {
  final LayoutState layoutState;
  final StatusState statusState;

  const App({
    super.key,
    required this.layoutState,
    required this.statusState,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AuthService.instance,
      builder: (context, _) {
        Widget homeWidget;

        if (!AuthService.instance.isInitialized) {
          homeWidget = const Scaffold(
            backgroundColor: AppColors.backgroundColor,
            body: Center(
              child: SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: AppColors.primaryColor,
                ),
              ),
            ),
          );
        } else if (AuthService.instance.isLoggedIn && !AuthService.instance.mustChangePassword) {
          homeWidget = AppShell(
            layoutState: layoutState,
            statusState: statusState,
          );
        } else {
          homeWidget = const LoginPage();
        }

        return MultiProvider(
          providers: [
            ChangeNotifierProvider<LayoutState>.value(value: layoutState),
            ChangeNotifierProvider<StatusState>.value(value: statusState),
          ],
          child: MaterialApp(
            title: 'NewTech MMS',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            scrollBehavior: const AppScrollBehavior(),
            home: homeWidget,
            routes: {
            '/enquiry-creation': (context) {
              layoutState.setTransactionSubItem('Enquiry Creation');
              return homeWidget;
            },
            '/quotation-manager': (context) {
              layoutState.setTransactionSubItem('Quotation Manager');
              return homeWidget;
            },
            '/material-inspection': (context) {
              layoutState.setTransactionSubItem('Material Inspection');
              return homeWidget;
            },
            '/party-payment': (context) {
              layoutState.setTransactionSubItem('Party Payment');
              return homeWidget;
            },
            '/sub-department-master': (context) => const SubDepartmentMasterPage(),
            '/head-master': (context) => const HeadMasterPage(),
          },
          onGenerateRoute: (settings) {
            final name = (settings.name ?? '').replaceAll('/', '').toLowerCase().trim();
            if (name == 'enquirycreation' || name == 'enquiry-creation' || name == 'enquiry') {
              layoutState.setTransactionSubItem('Enquiry Creation');
              return MaterialPageRoute(builder: (_) => homeWidget);
            }
            if (name == 'quotationmanager' || name == 'quotation-manager' || name == 'quotation') {
              layoutState.setTransactionSubItem('Quotation Manager');
              return MaterialPageRoute(builder: (_) => homeWidget);
            }
            if (name == 'materialinspection' || name == 'material-inspection' || name == 'inspection') {
              layoutState.setTransactionSubItem('Material Inspection');
              return MaterialPageRoute(builder: (_) => homeWidget);
            }
            if (name == 'partypayment' || name == 'party-payment' || name == 'payment') {
              layoutState.setTransactionSubItem('Party Payment');
              return MaterialPageRoute(builder: (_) => homeWidget);
            }
            return null;
          },
        ),
      );
      },
    );
  }
}
