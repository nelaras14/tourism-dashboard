# =============================================================================
# Constants — destinations, palettes, info, links
# =============================================================================

DEST_6 <- c("Canggu Bali","Ubud Bali","Labuan Bajo",
            "Mandalika Lombok","Danau Toba","Likupang")

DEST_GEO <- tibble::tibble(
  destination_name = DEST_6,
  lat  = c(-8.647, -8.519, -8.489, -8.898,  2.683,  1.672),
  lng  = c(115.131,115.262,119.868,116.299, 98.832,125.056),
  region = c("Bali","Bali","Flores","Lombok","Sumatra","Sulawesi"),
  icon   = c("\U0001F3C4","\U0001F33F","\U0001F98E","\U0001F3D6\UFE0F","\U0001F30A","\U0001F93F"),
  desc_id = c(
    "Pusat digital nomad & surf culture Bali",
    "Wisata budaya & spiritual Bali",
    "Gerbang Taman Nasional Komodo",
    "Sirkuit MotoGP & pantai eksotis",
    "Danau vulkanik terbesar di dunia",
    "Diving world-class & eco-tourism"
  ),
  desc_en = c(
    "Bali's digital nomad & surf culture hub",
    "Bali's cultural & spiritual heartland",
    "Gateway to Komodo National Park",
    "MotoGP circuit & exotic beaches",
    "World's largest volcanic lake",
    "World-class diving & eco-tourism"
  )
)

KEYWORD_MAP <- c(
  "Labuan Bajo"="Labuan Bajo","Likupang"="Likupang",
  "Mandalika"="Mandalika Lombok","Danau Toba"="Danau Toba",
  "Canggu"="Canggu Bali","Ubud"="Ubud Bali"
)

# Modern tropical palette (WCAG-friendly, 2026 trend)
DEST_PAL <- c(
  "Canggu Bali"      = "#0EA5E9",  # sky
  "Ubud Bali"        = "#8B5CF6",  # violet
  "Labuan Bajo"      = "#F97316",  # orange
  "Mandalika Lombok" = "#10B981",  # emerald
  "Danau Toba"       = "#EF4444",  # rose
  "Likupang"         = "#14B8A6"   # teal
)

SENT_COLS    <- c(positive="#10B981", negative="#F43F5E", neutral="#F59E0B")
CLUSTER_PAL  <- c("#F97316","#0EA5E9","#10B981","#8B5CF6")

# Modern qualitative palette for LDA topics (Tailwind-inspired)
TOPIC_PAL <- c("#0EA5E9","#8B5CF6","#F59E0B","#10B981",
               "#EF4444","#14B8A6","#EC4899","#6366F1")

DEST_PHOTOS <- c(
  "Canggu Bali"      = "canggu.jpg",
  "Ubud Bali"        = "ubud.jpg",
  "Labuan Bajo"      = "labuan.jpg",
  "Mandalika Lombok" = "mandalika.jpg",
  "Danau Toba"       = "toba.jpg",
  "Likupang"         = "likupang.jpg"
)

MAPS_LINKS <- c(
  "Canggu Bali"      = "https://www.google.com/maps/search/?api=1&query=Canggu+Bali",
  "Ubud Bali"        = "https://www.google.com/maps/search/?api=1&query=Ubud+Bali",
  "Labuan Bajo"      = "https://www.google.com/maps/search/?api=1&query=Labuan+Bajo",
  "Mandalika Lombok" = "https://www.google.com/maps/search/?api=1&query=Mandalika+Lombok",
  "Danau Toba"       = "https://www.google.com/maps/search/?api=1&query=Danau+Toba",
  "Likupang"         = "https://www.google.com/maps/search/?api=1&query=Likupang+Sulawesi"
)

BOOKING_LINKS <- list(
  "Canggu Bali" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Canggu",
    booking  ="https://www.booking.com/searchresults.html?ss=Canggu%2C+Bali",
    tiket    ="https://www.tiket.com/hotel?q=Canggu+Bali",
    airbnb   ="https://www.airbnb.com/s/Canggu--Bali--Indonesia/homes"),
  "Ubud Bali" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Ubud",
    booking  ="https://www.booking.com/searchresults.html?ss=Ubud%2C+Bali",
    tiket    ="https://www.tiket.com/hotel?q=Ubud+Bali",
    airbnb   ="https://www.airbnb.com/s/Ubud--Bali--Indonesia/homes"),
  "Labuan Bajo" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Labuan+Bajo",
    booking  ="https://www.booking.com/searchresults.html?ss=Labuan+Bajo",
    tiket    ="https://www.tiket.com/hotel?q=Labuan+Bajo",
    airbnb   ="https://www.airbnb.com/s/Labuan-Bajo--East-Nusa-Tenggara--Indonesia/homes"),
  "Mandalika Lombok" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Mandalika",
    booking  ="https://www.booking.com/searchresults.html?ss=Mandalika%2C+Lombok",
    tiket    ="https://www.tiket.com/hotel?q=Mandalika+Lombok",
    airbnb   ="https://www.airbnb.com/s/Mandalika--West-Nusa-Tenggara--Indonesia/homes"),
  "Danau Toba" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Danau+Toba",
    booking  ="https://www.booking.com/searchresults.html?ss=Lake+Toba",
    tiket    ="https://www.tiket.com/hotel?q=Danau+Toba",
    airbnb   ="https://www.airbnb.com/s/Lake-Toba--North-Sumatra--Indonesia/homes"),
  "Likupang" = list(
    traveloka="https://www.traveloka.com/en-id/hotel/indonesia?spec=Likupang",
    booking  ="https://www.booking.com/searchresults.html?ss=Likupang",
    tiket    ="https://www.tiket.com/hotel?q=Likupang",
    airbnb   ="https://www.airbnb.com/s/Likupang--North-Sulawesi--Indonesia/homes")
)
