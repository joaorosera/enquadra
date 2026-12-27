// Nomes em português do que os modelos reconhecem. m/f = artigo o/a.
const lista = t => Object.fromEntries(t.trim().split('\n').flatMap(l => l.split(';')).map(p => p.trim()).filter(Boolean).map(p => { const [en, pt] = p.split('='); return [en.trim(), pt.trim()]; }));
export const COCO = lista(`
vase=vaso; potted plant=planta f; wine glass=taça f; cup=xícara f; bowl=tigela f; bottle=garrafa f; book=livro; clock=relógio; teddy bear=ursinho; cat=gato; dog=cachorro; bird=pássaro; horse=cavalo; cow=vaca f; sheep=ovelha f
bicycle=bicicleta f; motorcycle=moto f; car=carro; boat=barco; bench=banco; umbrella=guarda-chuva; kite=pipa f; surfboard=prancha f; skateboard=skate; chair=cadeira f; handbag=bolsa f; backpack=mochila f; suitcase=mala f
pizza=pizza f; cake=bolo; sandwich=sanduíche; donut=rosquinha f; hot dog=cachorro-quente; banana=banana f; apple=maçã f; orange=laranja f; broccoli=brócolis; carrot=cenoura f; train=trem; airplane=avião; bus=ônibus; truck=caminhão; couch=sofá; bed=cama f`);
export const IMAGENET = lista(`
radio=rádio; vase=vaso; pot=planta f; flowerpot=planta f; daisy=flor f; rapeseed=flores fp; coffee mug=caneca f; cup=xícara f; espresso=café; coffeepot=cafeteira f; teapot=bule; pitcher=jarra f; goblet=taça f; red wine=vinho; wine bottle=vinho; beer glass=copo de cerveja; beer bottle=cerveja f; water bottle=garrafa f; plate=prato; tray=bandeja f; wooden spoon=colher de pau f; mixing bowl=tigela f; soup bowl=tigela f; frying pan=panela f; wok=panela f; Dutch oven=panela f; caldron=panela f
analog clock=relógio; wall clock=relógio; digital clock=relógio; grandfather clock=relógio; digital watch=relógio; hourglass=ampulheta f; stopwatch=relógio; candle=vela f; table lamp=abajur; lampshade=luminária f; torch=tocha f; spotlight=luz f; jack-o'-lantern=abóbora f
bookcase=estante f; bookshop=livraria f; library=biblioteca f; book jacket=livro; comic book=quadrinho; china cabinet=cristaleira f; medicine chest=armário; wardrobe=guarda-roupa; chiffonier=cômoda f; desk=mesa f; dining table=mesa f; studio couch=sofá; rocking chair=cadeira de balanço f; folding chair=cadeira f; barber chair=poltrona f; throne=poltrona f; four-poster=cama f; quilt=manta f; pillow=almofada f; window shade=janela f; window screen=janela f; shoji=janela f; doormat=tapete; prayer rug=tapete; theater curtain=cortina f; fire screen=lareira f
typewriter keyboard=máquina de escrever f; acoustic guitar=violão; electric guitar=guitarra f; banjo=banjo; violin=violino; cello=violoncelo; grand piano=piano; upright=piano; accordion=sanfona f; harmonica=gaita f; drum=tambor; sax=saxofone; trombone=trombone; tape player=toca-fitas; cassette player=toca-fitas; cassette=fita cassete f; CD player=som; loudspeaker=caixa de som f; Polaroid camera=câmera f; reflex camera=câmera f; tripod=tripé; projector=projetor; dial telephone=telefone antigo; pay-phone=orelhão; jukebox=jukebox f
teddy=ursinho; piggy bank=cofrinho; pinwheel=cata-vento; maraca=chocalho; mask=máscara f; Christmas stocking=meia de Natal f; bell cote=sino; chime=sino dos ventos; pedestal=escultura f; perfume=perfume; lipstick=batom; sunglasses=óculos mp; sunglass=óculos mp; cowboy hat=chapéu; sombrero=chapéu; running shoe=tênis; Loafer=sapato; sandal=sandália f; backpack=mochila f; purse=bolsa f; basketball=bola f; soccer ball=bola f; volleyball=bola f; dumbbell=halter; barbell=barra f
pizza=pizza f; cheeseburger=hambúrguer; hotdog=cachorro-quente; ice cream=sorvete; chocolate sauce=chocolate; trifle=sobremesa f; guacamole=guacamole; burrito=burrito; carbonara=macarrão; meat loaf=carne f; bagel=pão; French loaf=pão; pretzel=pretzel; banana=banana f; orange=laranja f; lemon=limão; strawberry=morango; pineapple=abacaxi; pomegranate=romã f; fig=figo; corn=milho; mushroom=cogumelo; bell pepper=pimentão; cucumber=pepino; broccoli=brócolis; cauliflower=couve-flor f; head cabbage=repolho; bakery=padaria f; restaurant=restaurante; eggnog=bebida f; cocktail shaker=coqueteleira f
seashore=praia f; sandbar=praia f; lakeside=lago; promontory=costa f; cliff=penhasco; valley=vale; alp=montanha f; volcano=vulcão; coral reef=recife; geyser=gêiser; breakwater=píer; dock=cais; dam=represa f; worm fence=cerca f; chainlink fence=cerca f; water tower=torre f; windmill=moinho; planetarium=cúpula f; stupa=templo; altar=altar; prison=construção f; mobile home=casa f; bannister=escada f; organ=órgão; locomotive=trem; steam locomotive=trem; bullet train=trem; freight car=trem; airliner=avião; warplane=avião; airship=dirigível; pier=píer; suspension bridge=ponte f; steel arch bridge=ponte f; viaduct=ponte f; beacon=farol; fountain=fonte f; church=igreja f; monastery=mosteiro; palace=palácio; castle=castelo; mosque=mesquita f; dome=cúpula f; bell cote=torre f; triumphal arch=arco; obelisk=obelisco; totem pole=totem; barn=celeiro; boathouse=casa f; greenhouse=estufa f; patio=varanda f; stone wall=muro; picket fence=cerca f; street sign=placa f; traffic light=semáforo; park bench=banco; streetcar=bonde; mountain bike=bicicleta f; bicycle-built-for-two=bicicleta f; tricycle=triciclo; motor scooter=moto f; moped=moto f; convertible=carro; sports car=carro; beach wagon=carro; minivan=carro; jeep=jipe; pickup=caminhonete f; racer=carro; canoe=canoa f; speedboat=lancha f; yawl=veleiro; catamaran=veleiro; umbrella=guarda-chuva; hammock=rede f; swing=balanço; balloon=balão; parachute=paraquedas; kite=pipa f; tabby=gato; tiger cat=gato; Persian cat=gato; Siamese cat=gato; Egyptian cat=gato; golden retriever=cachorro; Labrador retriever=cachorro; pug=cachorro; Chihuahua=cachorro; Shih-Tzu=cachorro; toy poodle=cachorro; French bulldog=cachorro; butterfly=borboleta f; monarch=borboleta f; bee=abelha f; macaw=arara f; hummingbird=beija-flor; flamingo=flamingo; peacock=pavão; goldfish=peixe; aquarium fish=peixe`);
// aparece no recorte = foto pior
export const EVITA = new Set(['television', 'screen', 'monitor', 'desktop computer', 'laptop', 'notebook', 'entertainment center', 'home theater', 'refrigerator', 'microwave', 'toilet seat', 'washbasin', 'cellular telephone', 'remote control', 'radiator', 'switch', 'dishwasher', 'washer', 'jean', 'miniskirt', 'swimming trunks', 'sock', 'ashcan', 'plastic bag', 'plunger']);
export const COMIDA = new Set('xícara,tigela,taça,garrafa,caneca,café,vinho,cerveja,copo de cerveja,prato,pizza,bolo,sanduíche,rosquinha,cachorro-quente,banana,maçã,laranja,brócolis,cenoura,hambúrguer,sorvete,chocolate,sobremesa,guacamole,burrito,macarrão,carne,pão,pretzel,limão,morango,abacaxi,romã,figo,milho,cogumelo,pimentão,pepino,couve-flor,repolho,bebida'.split(','));
export function traduz(mapa, en) {
  const v = mapa[en]; if (!v) return null;
  const m = v.match(/^(.*?)(?: (f|fp|mp))?$/), g = m[2] || 'm';
  return { nome: m[1], art: { m: 'o', f: 'a', mp: 'os', fp: 'as' }[g] };
}

// quanto cada coisa rende como assunto (o resto vale 1)
const FRACOS = { mesa: .35, sofá: .3, cama: .3, armário: .3, 'guarda-roupa': .25, janela: .4, cortina: .25, tapete: .3, muro: .5, cerca: .45, placa: .4, almofada: .3, manta: .3, vale: .6, penhasco: .7, cadeira: .5, 'caixa de som': .5, livraria: .5, biblioteca: .7, som: .7, prato: .6, tigela: .6, panela: .4, bolsa: .4, mochila: .4, tênis: .4, sandália: .2, sapato: .4, chapéu: .7, bola: .7, restaurante: .5, muda: .5 };
const PONTE = new Set(['viaduct', 'suspension bridge', 'steel arch bridge', 'bridge']);
// cats de cada pedaço -> soma por nome em português; "pier" vira ponte quando a cena tem ponte
export function resume(lista) {
  const temPonte = lista.reduce((s, cs) => s + cs.reduce((a, c) => a + (PONTE.has(c.en) ? c.score : 0), 0), 0) > .3;
  // persiana e corrimão são só listras paralelas: num lugar cheio de janela, 'escada' quase sempre é persiana
  const total = nome => lista.reduce((s, cs) => s + cs.reduce((a, c) => a + (!EVITA.has(c.en) && traduz(IMAGENET, c.en)?.nome === nome ? c.score : 0), 0), 0), persiana = total('janela') > total('escada');
  return lista.map(cs => {
    const soma = {}; let mau = 0;
    for (const { en, score } of cs) {
      if (EVITA.has(en)) { mau += score; continue; }
      const t = temPonte && en === 'pier' ? { nome: 'ponte', art: 'a' } : traduz(IMAGENET, en); if (!t || (persiana && t.nome === 'escada')) continue;
      (soma[t.nome] ||= { ...t, certeza: 0, peso: FRACOS[t.nome] ?? 1 }).certeza += score;
    }
    const b = Object.values(soma).sort((p, q) => q.certeza * q.peso - p.certeza * p.peso)[0];
    return { bom: b && b.certeza > .2 ? b : null, mau };
  });
}

export const CONSTRUCAO = new Set('ponte,píer,cais,represa,prédio,igreja,mosteiro,palácio,castelo,mesquita,cúpula,torre,arco,obelisco,farol,celeiro,casa,moinho,escada,templo,construção,biblioteca,estante'.split(','));
