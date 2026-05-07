setwd("C:/Users/ASUS/tourism-dashboard/dashboard")
Sys.setenv(GEMINI_API_KEY = "AIzaSyD4U5RY9wUUIpjtT-D7clkuuVS6wh1-rn4")
shiny::runApp("app.R", port = 3838, launch.browser = FALSE)
