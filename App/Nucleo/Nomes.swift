import Foundation

public struct Nome: Equatable, Sendable { public var artigo, nome: String, comida: Bool }

/// O que o classificador da Apple reconhece e rende foto: rótulo | nome | peso | c = comida.
public enum Nomes {
    static let tabela = """
    vase|o vaso|1;plant|a planta|1;decorative_plant|a planta|1;bonsai|o bonsai|1.1;cactus|o cacto|1;ferns|a samambaia|.9;flower|a flor|1.1;flower_arrangement|o arranjo|1.1;bouquet|o buquê|1.1
    rose|a rosa|1.1;orchid|a orquídea|1.1;tulip|a tulipa|1.1;sunflower|o girassol|1.1;daisy|a margarida|1.1;lily|o lírio|1.1;terrarium|o terrário|1;wreath|a guirlanda|.8;tree|a árvore|.7
    palm_tree|a palmeira|.9;christmas_tree|a árvore de Natal|1;foliage|a folhagem|.6;mushroom|o cogumelo|1;lamp|a luminária|.9;lantern|a lanterna|1;candle|a vela|1;candlestick|o castiçal|1;chandelier|o lustre|.9
    fireplace|a lareira|.9;light_bulb|a lâmpada|.6;stained_glass|o vitral|1;clock|o relógio|.9;hourglass|a ampulheta|1;watch|o relógio|.9;timepiece|o relógio|.8;stereo|o som|.8;speakers_music|a caixa de som|.6
    typewriter|a máquina de escrever|1.1;camera|a câmera|.9;cassette|a fita cassete|.8;telescope|o telescópio|.9;microphone|o microfone|.8;compass|a bússola|.9;binoculars|o binóculo|.8;guitar|o violão|1.1;ukulele|o ukulele|1.1
    piano|o piano|1;violin|o violino|1.1;drum|o tambor|.9;saxophone|o saxofone|1;trumpet|o trompete|1;accordion|a sanfona|1;harp|a harpa|1;musical_instrument|o instrumento|.9;string_instrument|o instrumento|.9
    book|o livro|.7;bookshelf|a estante|.7;painting|o quadro|.7;frame|o quadro|.6;statue|a escultura|1;figurine|a miniatura|.9;doll|a boneca|.8;stuffed_animals|a pelúcia|.8;toy|o brinquedo|.7
    vehicle_toy|o carrinho|.8;train_toy|o trenzinho|.8;origami|o origami|.9;chess|o xadrez|1;puzzles|o quebra-cabeça|.6;decoration|a decoração|.6;christmas_decoration|a decoração de Natal|.9;gift|o presente|.8;mask|a máscara|.9
    art|a arte|.7;snowman|o boneco de neve|1;easter_egg|o ovo|.8;umbrella|o guarda-chuva|.8;hat|o chapéu|.8;cowboy_hat|o chapéu|.9;sunglasses|os óculos|.8;sneaker|o tênis|.8;high_heel|o salto|.8
    jewelry|a joia|.9;trophy|o troféu|.8;soccer|a bola|.6;ball|a bola|.6;motorcycle|a moto|1.1;bicycle|a bicicleta|1;automobile|o carro|.7;convertible|o conversível|1;sportscar|o carro|1.1
    skateboard|o skate|.9;surfboard|a prancha|.9;hammock|a rede|.9;chair|a cadeira|.5;armchair|a poltrona|.6;chaise|a poltrona|.6;stool|o banquinho|.5;swivel_chair|a cadeira|.3;basket_container|o cesto|.6
    pillow|a almofada|.4;curtain|a cortina|.3;window|a janela|.5;door|a porta|.5;stairs|a escada|.7;balcony|a varanda|.7;porch|a varanda|.7;coffee|o café|1.1|c;mug|a caneca|.9|c
    cup|a xícara|.8|c;tea_drink|o chá|1|c;teapot|o bule|1|c;kettle|a chaleira|.8|c;wine|o vinho|1|c;red_wine|o vinho|1|c;white_wine|o vinho|1|c;wine_bottle|o vinho|.9|c;beer|a cerveja|.9|c
    cocktail|o drink|1.1|c;drink|a bebida|.8|c;juice|o suco|.9|c;smoothie|a vitamina|.9|c;drinking_glass|o copo|.6|c;decanter|a jarra|.8|c;bottle|a garrafa|.5|c;food|a comida|.9|c;fruit|a fruta|.9|c
    pizza|a pizza|1.1|c;hamburger|o hambúrguer|1.1|c;cake|o bolo|1.1|c;birthday_cake|o bolo|1.1|c;cupcake|o cupcake|1|c;dessert|a sobremesa|1.1|c;ice_cream|o sorvete|1.1|c;bread|o pão|.9|c;croissant|o croissant|1.1|c
    donut|a rosquinha|1.1|c;pancake|a panqueca|1.1|c;sushi|o sushi|1.1|c;salad|a salada|1|c;pasta|o macarrão|1|c;spaghetti|o espaguete|1|c;steak|o bife|1|c;soup|a sopa|.9|c;sandwich|o sanduíche|1|c
    cheese|o queijo|.8|c;egg|o ovo|.7|c;apple|a maçã|.8|c;banana|a banana|.7|c;strawberry|o morango|1|c;pineapple|o abacaxi|.9|c;watermelon|a melancia|.9|c;lemon|o limão|.9|c;grape|a uva|.9|c
    chocolate|o chocolate|1|c;cookie|o biscoito|.9|c;baked_goods|o assado|.9|c;fries|a batata frita|.9|c;hotdog|o cachorro-quente|.9|c;taco|o taco|1|c;popcorn|a pipoca|.9|c;seafood|o fruto do mar|.9|c;bowl|a tigela|.6|c
    plate|o prato|.5|c;tableware|a mesa posta|.6|c;pot_cooking|a panela|.5|c;cat|o gato|1.4;kitten|o gatinho|1.4;adult_cat|o gato|1.4;dog|o cachorro|1.4;bird|o pássaro|1.2;parrot|o papagaio|1.2
    horse|o cavalo|1.2;rabbit|o coelho|1.3;fish|o peixe|1;fishtank|o aquário|.9;butterfly|a borboleta|1.2;bee|a abelha|1.1;turtle|a tartaruga|1.1;cow|a vaca|1;swan|o cisne|1.2
    insect|o inseto|.9;mountain|a montanha|1.1;beach|a praia|1;ocean|o mar|1;shore|a costa|1;lake|o lago|1;river|o rio|1;waterfall|a cachoeira|1.2;sunset_sunrise|o pôr do sol|1.2
    rainbow|o arco-íris|1.2;moon|a lua|1.1;night_sky|o céu|.5;blue_sky|o céu|.4;cloudy|as nuvens|.5;sky|o céu|.4;forest|a mata|.9;garden|o jardim|.9;path|o caminho|.8
    road|a estrada|.7;desert|o deserto|1;sand_dune|as dunas|1;cliff|o penhasco|1;canyon|o cânion|1.1;snow|a neve|.8;rocks|as pedras|.7;cityscape|a cidade|1;skyscraper|o prédio|.9
    building|o prédio|.7;tower|a torre|1;clock_tower|a torre|1;castle|o castelo|1.1;bridge|a ponte|1.1;arch|o arco|1;dome|a cúpula|1;lighthouse|o farol|1.2;fountain|a fonte|1
    house_single|a casa|.7;street|a rua|.7;storefront|a loja|.7;boat|o barco|1;sailboat|o veleiro|1.1;dock|o píer|1;pier|o píer|1;ferris_wheel|a roda-gigante|1.2;carousel|o carrossel|1.1
    fireworks|os fogos|1.2;graffiti|o grafite|1;monument|o monumento|1;ruins|as ruínas|1;windmill|o moinho|1.1;airplane|o avião|1;balloon_hotair|o balão|1.2;balloon|o balão|.8;swimming|a piscina|.7
    pool|a piscina|.8;bench|o banco|.7;lamppost|o poste|.7;train_real|o trem|1;tramway|o bonde|1;fire|o fogo|1
    """
    /// Aparece no recorte = foto pior.
    static let tabelaEvita = "television:.9,computer_monitor:.8,computer:.6,laptop:.5,phone:.5,computer_keyboard:.4,computer_mouse:.4,toilet_seat:1,trash_can:.8,refrigerator:.5,microwave:.5,laundry_machine:.6,dishwasher:.6,washbasin:.4,cord:.5,circuit_board:.4,jeans:.7,sock:.8,footwear:.4,bedding:.3,screenshot:1,document:.6,receipt:1,printed_page:.5,electric_fan:.3,vacuum:.6,license_plate:.6,credit_card:1,passport:1,cardboard_box:.5,thermostat:.6,extinguisher:.6,keypad:.6,crutch:.6,diaper:1,medicine:.6"

    public static let bons: [String: (nome: Nome, peso: Double)] = {
        var d: [String: (Nome, Double)] = [:]
        for p in tabela.components(separatedBy: CharacterSet(charactersIn: ";\n")) {
            let a = p.trimmingCharacters(in: .whitespaces).components(separatedBy: "|"); guard a.count >= 3, let e = a[1].firstIndex(of: " ") else { continue }
            d[a[0]] = (Nome(artigo: String(a[1][..<e]), nome: String(a[1][a[1].index(after: e)...]), comida: a.count > 3), Double(a[2].hasPrefix(".") ? "0" + a[2] : a[2]) ?? 0.5)
        }
        return d
    }()
    public static let evita: [String: Double] = Dictionary(uniqueKeysWithValues: tabelaEvita.components(separatedBy: ",").map { let a = $0.components(separatedBy: ":"); return (a[0], Double(a[1].hasPrefix(".") ? "0" + a[1] : a[1]) ?? 0.5) })

    static let construcoes: Set<String> = ["ponte", "píer", "prédio", "torre", "castelo", "arco", "cúpula", "farol", "monumento", "ruínas", "moinho", "casa", "escada", "loja", "cidade", "estante"]
}
extension Nome { public var modo: Modo { comida ? .comida : Nomes.construcoes.contains(nome) ? .construcao : .objeto } }
