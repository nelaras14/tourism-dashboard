# =============================================================================
# UI structure — single-page dashboardPage with tabItems
# Sidebar menu & content render dynamically based on mode + language
# =============================================================================

build_ui <- function() {
  dashboardPage(
    skin = "blue",
    dashboardHeader(
      title = tagList(ico("umbrella-beach"), tags$span("Smart Tourism ID")),
      titleWidth = 240
    ),

    dashboardSidebar(width = 240,
      tags$head(
        # External stylesheet — easier to inspect & cache than inline string
        tags$link(rel = "stylesheet", type = "text/css", href = "custom.css"),
        tags$link(rel = "icon", href = "data:,"),
        tags$meta(name = "viewport",
                  content = "width=device-width, initial-scale=1, viewport-fit=cover"),
        tags$script(HTML("
          (function(){
            // Trigger plotly resize after tab switches for proper responsive width
            $(document).on('shown.bs.tab shown.lite-tab', function(){
              setTimeout(function(){ $(window).trigger('resize'); }, 80);
            });
          })();
        "))
      ),
      uiOutput("ui_sidebar_menu"),
      uiOutput("ui_sidebar_info")
    ),

    dashboardBody(
      uiOutput("ui_landing"),

      tabItems(
        tabItem(tabName = "overview",
          uiOutput("ui_overview_content")
        ),

        tabItem(tabName = "destinasi",
          uiOutput("ui_destinasi_tabs"),
          uiOutput("ui_dest_page"),
          uiOutput("ui_ai_destinasi")
        ),

        tabItem(tabName = "sentiment",
          uiOutput("ui_sentiment_page")
        ),

        tabItem(tabName = "profil",
          uiOutput("ui_profil_page")
        ),

        tabItem(tabName = "forecast",
          uiOutput("ui_forecast_page")
        ),

        tabItem(tabName = "rekomendasi",
          uiOutput("ui_rekomendasi_page")
        ),

        tabItem(tabName = "explorer",
          uiOutput("ui_explorer_page")
        ),

        tabItem(tabName = "settings",
          uiOutput("ui_settings_page")
        )
      )
    )
  )
}
