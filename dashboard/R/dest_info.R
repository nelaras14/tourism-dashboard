# =============================================================================
# Bilingual destination details (ID + EN)
# =============================================================================

DEST_INFO <- list(
  "Canggu Bali" = list(
    tagline      = list(id="Surf, Café & Digital Nomad Paradise",
                        en="Surf, Café & Digital Nomad Paradise"),
    emoji        = "\U0001F3C4",
    best_months  = list(id="Apr-Okt (musim kering)", en="Apr-Oct (dry season)"),
    budget_est   = list(id="Rp 400-800 rb/hari", en="Rp 400-800k/day"),
    highlights   = list(id=c("Echo Beach surfing spot","Pasar Canggu seni lokal","Kerobokan food scene","Batu Bolong Temple","Berawa Beach sunset"),
                        en=c("Echo Beach surfing spot","Canggu Local Arts Market","Kerobokan food scene","Batu Bolong Temple","Berawa Beach sunset")),
    hotels = list(list(tier="Luxury",name="The Layar Private Villas",price="Rp 3-8 jt/malam"),
                  list(tier="Mid",   name="Katamama / Hotel Tugu",   price="Rp 800rb-2 jt/malam"),
                  list(tier="Budget",name="Kos & Hostel Canggu",     price="Rp 150-350rb/malam")),
    transport = list(id=c("Scooter sewaan (Rp 80-120rb/hari)","GoJek/Grab tersedia","Blue Bird taxi"),
                     en=c("Scooter rental (Rp 80-120k/day)","GoJek/Grab available","Blue Bird taxi")),
    itinerary = list(
      id=list("Hari 1"="Echo Beach surfing -> Pererenan cafe hopping -> Sunset di Batu Bolong",
              "Hari 2"="Yoga class pagi -> Pasar Canggu belanja seni -> Berawa Beach",
              "Hari 3"="Motor tour ke Seminyak -> Spa relaksasi -> Malam: Night market"),
      en=list("Day 1"="Echo Beach surfing -> Pererenan cafe hopping -> Sunset at Batu Bolong",
              "Day 2"="Morning yoga class -> Canggu Market art shopping -> Berawa Beach",
              "Day 3"="Scooter tour to Seminyak -> Relax spa -> Night market evening")),
    tips = list(id=c("Sewa scooter untuk mobilitas optimal","Reservasi villa min. 1 minggu di peak season","Coba nasi campur lokal di warung pinggir jalan"),
                en=c("Rent a scooter for optimal mobility","Book villa min. 1 week ahead in peak season","Try local nasi campur at street warung"))
  ),
  "Ubud Bali" = list(
    tagline      = list(id="Budaya, Spiritualitas & Terraced Rice Fields",
                        en="Culture, Spirituality & Terraced Rice Fields"),
    emoji        = "\U0001F33F",
    best_months  = list(id="Apr-Okt (musim kering)", en="Apr-Oct (dry season)"),
    budget_est   = list(id="Rp 350-700 rb/hari", en="Rp 350-700k/day"),
    highlights   = list(id=c("Tegalalang Rice Terrace","Monkey Forest Sanctuary","Ubud Palace & Puri Saren","Tirta Empul Temple","Campuhan Ridge Walk"),
                        en=c("Tegalalang Rice Terrace","Monkey Forest Sanctuary","Ubud Palace & Puri Saren","Tirta Empul Temple","Campuhan Ridge Walk")),
    hotels = list(list(tier="Luxury",name="COMO Uma Ubud / Four Seasons",price="Rp 4-15 jt/malam"),
                  list(tier="Mid",   name="Alaya Resort / Maya Ubud",    price="Rp 800rb-2 jt/malam"),
                  list(tier="Budget",name="Guesthouse area Penestanan",  price="Rp 200-450rb/malam")),
    transport = list(id=c("Scooter sewaan (Rp 80-120rb/hari)","Driver lokal (Rp 400-600rb/hari)","Sepeda (flat area saja)"),
                     en=c("Scooter rental (Rp 80-120k/day)","Local driver (Rp 400-600k/day)","Bicycle (flat area only)")),
    itinerary = list(
      id=list("Hari 1"="Tegalalang Rice Terrace -> Ubud Art Market -> Kecak Dance sore hari",
              "Hari 2"="Campuhan Ridge Walk -> Cooking class -> Monkey Forest",
              "Hari 3"="Tirta Empul purification -> Ubud Museum -> Wayang performance malam"),
      en=list("Day 1"="Tegalalang Rice Terrace -> Ubud Art Market -> Kecak Dance at sunset",
              "Day 2"="Campuhan Ridge Walk -> Cooking class -> Monkey Forest",
              "Day 3"="Tirta Empul purification -> Ubud Museum -> Evening Wayang performance")),
    tips = list(id=c("Kunjungi Tegalalang sebelum pukul 8 untuk menghindari keramaian","Bawa kain sarung untuk masuk pura","Restoran di Jl. Bisma menawarkan view lembah spektakuler"),
                en=c("Visit Tegalalang before 8am to avoid crowds","Bring a sarong to enter temples","Restaurants on Jl. Bisma offer spectacular valley views"))
  ),
  "Labuan Bajo" = list(
    tagline      = list(id="Gerbang Komodo & Surga Bawah Laut",
                        en="Komodo Gateway & Underwater Paradise"),
    emoji        = "\U0001F98E",
    best_months  = list(id="Apr-Des (kering, visibilitas diving terbaik)", en="Apr-Dec (dry, best diving visibility)"),
    budget_est   = list(id="Rp 600rb-1.5 jt/hari", en="Rp 600k-1.5M/day"),
    highlights   = list(id=c("Taman Nasional Komodo & dragon","Pink Beach (pasir merah muda)","Pulau Padar panorama puncak","Manta Point snorkeling","Pulau Rinca wildlife"),
                        en=c("Komodo National Park & dragons","Pink Beach (pink-sand)","Padar Island summit panorama","Manta Point snorkeling","Rinca Island wildlife")),
    hotels = list(list(tier="Luxury",name="Ayana Komodo / Bintang Flores",     price="Rp 2-6 jt/malam"),
                  list(tier="Mid",   name="Plataran Komodo / Under Sailing",   price="Rp 600rb-1.8jt/malam"),
                  list(tier="Budget",name="Guesthouse kota Labuan Bajo",       price="Rp 200-450rb/malam")),
    transport = list(id=c("Kapal boat charter (Rp 500rb-3jt/hari)","Ojek motor kota (Rp 20-50rb)","Speedboat ke pulau dari pelabuhan"),
                     en=c("Charter boat (Rp 500k-3M/day)","Town motorbike taxi (Rp 20-50k)","Speedboat to islands from harbor")),
    itinerary = list(
      id=list("Hari 1"="Tiba -> Charter boat ke Pulau Padar (sunrise trek) -> Pink Beach snorkeling",
              "Hari 2"="Full day TNK: Pulau Komodo + Rinca -> komodo dragon trekking",
              "Hari 3"="Manta Point diving/snorkeling -> Kota LB belanja oleh-oleh"),
      en=list("Day 1"="Arrive -> Charter boat to Padar Island (sunrise trek) -> Pink Beach snorkeling",
              "Day 2"="Full-day Komodo NP: Komodo + Rinca -> dragon trekking",
              "Day 3"="Manta Point diving/snorkeling -> LB town souvenir shopping")),
    tips = list(id=c("Book paket boat 2-3 hari untuk efisiensi biaya","SIMAKSI tiket masuk TNK wajib dibeli di pelabuhan","Bawa snorkeling gear sendiri untuk hemat"),
                en=c("Book a 2-3 day boat package for cost efficiency","SIMAKSI park ticket must be bought at the harbor","Bring your own snorkel gear to save money"))
  ),
  "Mandalika Lombok" = list(
    tagline      = list(id="MotoGP Circuit, Pantai Eksotis & Budaya Sasak",
                        en="MotoGP Circuit, Exotic Beaches & Sasak Culture"),
    emoji        = "\U0001F3D6\UFE0F",
    best_months  = list(id="Mei-Sep (musim kering, ombak terbaik)", en="May-Sep (dry season, best waves)"),
    budget_est   = list(id="Rp 350-750 rb/hari", en="Rp 350-750k/day"),
    highlights   = list(id=c("Sirkuit Internasional Mandalika (MotoGP)","Pantai Kuta Lombok (pasir merica)","Pantai Tanjung Aan","Desa Sade budaya Sasak","Bukit Merese sunset"),
                        en=c("Mandalika International Circuit (MotoGP)","Kuta Lombok Beach (pepper-grain sand)","Tanjung Aan Beach","Sade Village Sasak culture","Merese Hill sunset")),
    hotels = list(list(tier="Luxury",name="The Paramount / Pullman Mandalika", price="Rp 2-5 jt/malam"),
                  list(tier="Mid",   name="Novotel Mandalika / Kuta Beach",    price="Rp 500rb-1.5jt/malam"),
                  list(tier="Budget",name="Homestay Kuta Lombok",              price="Rp 150-350rb/malam")),
    transport = list(id=c("Scooter sewaan (Rp 80-150rb/hari)","Cidomo kereta kuda tradisional","Ojek lokal (Rp 15-40rb)"),
                     en=c("Scooter rental (Rp 80-150k/day)","Cidomo traditional horse cart","Local ojek (Rp 15-40k)")),
    itinerary = list(
      id=list("Hari 1"="Pantai Kuta Lombok -> Bukit Merese trek -> Tanjung Aan snorkeling",
              "Hari 2"="Desa Sade (tenun Sasak + adat) -> Sirkuit Mandalika tour -> Pantai Seger",
              "Hari 3"="Surfing Gerupuk -> Seafood pasar ikan -> Sunset Bukit Merese"),
      en=list("Day 1"="Kuta Lombok Beach -> Merese Hill trek -> Tanjung Aan snorkeling",
              "Day 2"="Sade Village (Sasak weaving) -> Mandalika Circuit tour -> Seger Beach",
              "Day 3"="Surfing at Gerupuk -> Fish-market seafood -> Merese Hill sunset")),
    tips = list(id=c("Coba kain tenun ikat Sasak sebagai oleh-oleh autentik","Peak season MotoGP harga naik 3x","Air Pantai Kuta jernih, aman snorkeling tanpa pemandu"),
                en=c("Try Sasak ikat weaving as an authentic souvenir","MotoGP peak season prices rise 3x","Kuta Beach water is clear, safe to snorkel without a guide"))
  ),
  "Danau Toba" = list(
    tagline      = list(id="Danau Vulkanik Terbesar di Dunia & Heritage Batak",
                        en="World's Largest Volcanic Lake & Batak Heritage"),
    emoji        = "\U0001F30A",
    best_months  = list(id="Jun-Sep (kering), Jan-Feb (tenang)", en="Jun-Sep (dry), Jan-Feb (calm)"),
    budget_est   = list(id="Rp 300-600 rb/hari", en="Rp 300-600k/day"),
    highlights   = list(id=c("Pulau Samosir (pulau di dalam danau)","Desa Tomok makam raja Batak","Sipiso-piso Waterfall","Bukit Holbung panorama 360 derajat","Huta Siallagan desa adat"),
                        en=c("Samosir Island (island within the lake)","Tomok Village Batak king tombs","Sipiso-piso Waterfall","Holbung Hill 360-degree panorama","Huta Siallagan traditional village")),
    hotels = list(list(tier="Luxury",name="Toba Caldera Resort / Niagara Hotel", price="Rp 1-3 jt/malam"),
                  list(tier="Mid",   name="Taman Simalem Resort / Toledo Inn",   price="Rp 400-900rb/malam"),
                  list(tier="Budget",name="Guesthouse Samosir Tuk Tuk area",     price="Rp 120-300rb/malam")),
    transport = list(id=c("Ferry ke Samosir dari Ajibata (Rp 15-25rb)","Scooter di Samosir (Rp 80-120rb/hari)","Rental mobil (Rp 400-600rb/hari)"),
                     en=c("Ferry to Samosir from Ajibata (Rp 15-25k)","Scooter on Samosir (Rp 80-120k/day)","Car rental (Rp 400-600k/day)")),
    itinerary = list(
      id=list("Hari 1"="Ferry ke Samosir -> Desa Tomok makam Raja Sidabutar -> Sunset di Tuk Tuk",
              "Hari 2"="Bukit Holbung (360 derajat view) -> Huta Siallagan stone chairs -> Danau renang",
              "Hari 3"="Sipiso-piso Waterfall -> Belanja ulos Batak -> Kembali Medan"),
      en=list("Day 1"="Ferry to Samosir -> Tomok Village King Sidabutar tombs -> Sunset at Tuk Tuk",
              "Day 2"="Holbung Hill (360-degree view) -> Huta Siallagan stone chairs -> Lake swim",
              "Day 3"="Sipiso-piso Waterfall -> Buy Batak ulos -> Return to Medan")),
    tips = list(id=c("Kunjungi Sipiso-piso pagi hari sebelum kabut turun","Cicip arsik ikan mas bumbu Batak khas Samosir","Bawa jaket - suhu malam Samosir 17-20 derajat C"),
                en=c("Visit Sipiso-piso early morning before fog descends","Try arsik (Batak-spiced carp), a Samosir specialty","Bring a jacket - Samosir nights are 17-20 degrees C"))
  ),
  "Likupang" = list(
    tagline      = list(id="Hidden Gem Diving & Eco-Tourism Sulawesi Utara",
                        en="Hidden Gem Diving & Eco-Tourism in North Sulawesi"),
    emoji        = "\U0001F93F",
    best_months  = list(id="Okt-Apr (terbaik), hindari Jun-Agu (gelombang)", en="Oct-Apr (best), avoid Jun-Aug (waves)"),
    budget_est   = list(id="Rp 350-700 rb/hari", en="Rp 350-700k/day"),
    highlights   = list(id=c("Pulau Gangga diving & snorkeling premium","Pantai Paal pasir putih terjaga","Bangka Island coral reef","Taman Wisata Alam Batuputih","Mangrove eco-tour"),
                        en=c("Gangga Island premium diving & snorkeling","Paal Beach pristine white sand","Bangka Island coral reef","Batuputih Nature Park","Mangrove eco-tour")),
    hotels = list(list(tier="Luxury",name="Gangga Island Resort & Spa",  price="Rp 2-5 jt/malam"),
                  list(tier="Mid",   name="Likupang Beach Resort",       price="Rp 500rb-1.2jt/malam"),
                  list(tier="Budget",name="Homestay lokal Likupang",     price="Rp 150-350rb/malam")),
    transport = list(id=c("Dari Manado: 1.5 jam bus/rental","Speed boat ke pulau (Rp 200-500rb)","Ojek lokal (Rp 20-50rb)"),
                     en=c("From Manado: 1.5h bus/rental","Speed boat to islands (Rp 200-500k)","Local ojek (Rp 20-50k)")),
    itinerary = list(
      id=list("Hari 1"="Tiba dari Manado -> Pantai Paal snorkeling -> Mangrove eco-tour sore",
              "Hari 2"="Full day Pulau Gangga diving/snorkeling -> Sunset di Gangga Island",
              "Hari 3"="Bangka Island coral diving -> Taman Wisata Batuputih -> Kembali Manado"),
      en=list("Day 1"="Arrive from Manado -> Paal Beach snorkeling -> Afternoon mangrove eco-tour",
              "Day 2"="Full-day Gangga Island diving/snorkeling -> Sunset at Gangga Island",
              "Day 3"="Bangka Island coral diving -> Batuputih Nature Park -> Return to Manado")),
    tips = list(id=c("Likupang paling sepi - ideal untuk wisata low-crowd","Dari Manado bisa kombinasi dengan Bunaken","Bawa uang tunai - ATM terbatas di area Likupang"),
                en=c("Likupang is the quietest - ideal for low-crowd travel","From Manado you can combine with Bunaken","Bring cash - ATMs are scarce in the Likupang area"))
  )
)

# Helper to fetch bilingual field
di <- function(d, key, lang = "id") {
  v <- DEST_INFO[[d]][[key]]
  if (is.list(v) && !is.null(v[[lang]])) return(v[[lang]])
  if (is.list(v) && !is.null(v[["id"]])) return(v[["id"]])
  v
}
