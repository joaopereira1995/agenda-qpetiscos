/* Order catalog adapter; prices in integer cents. */
(function(root){
'use strict';
const catalog=[
  {
    "id": "1-1-1",
    "category": "QPetiscos",
    "name": "Bolo do caco c/manteiga de alho",
    "description": "",
    "variant": "",
    "cents": 460
  },
  {
    "id": "1-2-1",
    "category": "QPetiscos",
    "name": "Mini Bolo caco c/manteiga de alho",
    "description": "",
    "variant": "",
    "cents": 250
  },
  {
    "id": "1-3-1",
    "category": "QPetiscos",
    "name": "Pires de Azeitonas",
    "description": "",
    "variant": "",
    "cents": 180
  },
  {
    "id": "1-4-1",
    "category": "QPetiscos",
    "name": "QOvos Rotos Tradicionais",
    "description": "",
    "variant": "",
    "cents": 640
  },
  {
    "id": "1-5-1",
    "category": "QPetiscos",
    "name": "Alheira c/Ovo",
    "description": "",
    "variant": "",
    "cents": 640
  },
  {
    "id": "1-6-1",
    "category": "QPetiscos",
    "name": "Pimentos Padrón",
    "description": "",
    "variant": "",
    "cents": 690
  },
  {
    "id": "1-7-1",
    "category": "QPetiscos",
    "name": "Lapas",
    "description": "",
    "variant": "",
    "cents": 2350
  },
  {
    "id": "1-8-1",
    "category": "QPetiscos",
    "name": "Tábua Mista",
    "description": "Queijo, presunto, chouriço, azeitonas",
    "variant": "",
    "cents": 1280
  },
  {
    "id": "1-9-1",
    "category": "QPetiscos",
    "name": "Tábua de Presunto ou Chouriço",
    "description": "",
    "variant": "",
    "cents": 630
  },
  {
    "id": "1-10-1",
    "category": "QPetiscos",
    "name": "Tábua de Queijo",
    "description": "",
    "variant": "",
    "cents": 640
  },
  {
    "id": "2-1-1",
    "category": "QFrancesinhas",
    "name": "“A Madeirense”",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, bife, queijo, ovo e batatas",
    "variant": "Meia dose",
    "cents": 1040
  },
  {
    "id": "2-1-2",
    "category": "QFrancesinhas",
    "name": "“A Madeirense”",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, bife, queijo, ovo e batatas",
    "variant": "Inteira",
    "cents": 1180
  },
  {
    "id": "2-2-1",
    "category": "QFrancesinhas",
    "name": "QEstrela Madeirense",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, lombo de boi, queijo, ovo e batatas",
    "variant": "Meia dose",
    "cents": 1510
  },
  {
    "id": "2-2-2",
    "category": "QFrancesinhas",
    "name": "QEstrela Madeirense",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, lombo de boi, queijo, ovo e batatas",
    "variant": "Inteira",
    "cents": 1710
  },
  {
    "id": "2-3-1",
    "category": "QFrancesinhas",
    "name": "QBela",
    "description": "Pão de forma, fiambre, linguiça, bife, queijo, ovo e batatas",
    "variant": "Meia dose",
    "cents": 940
  },
  {
    "id": "2-3-2",
    "category": "QFrancesinhas",
    "name": "QBela",
    "description": "Pão de forma, fiambre, linguiça, bife, queijo, ovo e batatas",
    "variant": "Inteira",
    "cents": 1080
  },
  {
    "id": "2-4-1",
    "category": "QFrancesinhas",
    "name": "QHamburguesinha",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, hambúrguer de vaca, queijo, ovo e batatas",
    "variant": "",
    "cents": 1300
  },
  {
    "id": "2-5-1",
    "category": "QFrancesinhas",
    "name": "“A Madeirense” Vegetariana",
    "description": "Bolo do caco, manteiga d’alho, hambúrguer vegetariano, queijo, ovo e batata",
    "variant": "",
    "cents": 1300
  },
  {
    "id": "2-6-1",
    "category": "QFrancesinhas",
    "name": "“A Madeirense” Frango",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, bife de frango, queijo, ovo e batatas",
    "variant": "Meia dose",
    "cents": 1040
  },
  {
    "id": "2-6-2",
    "category": "QFrancesinhas",
    "name": "“A Madeirense” Frango",
    "description": "Bolo do caco, manteiga d’alho, fiambre, linguiça, bife de frango, queijo, ovo e batatas",
    "variant": "Inteira",
    "cents": 1180
  },
  {
    "id": "2-7-1",
    "category": "QFrancesinhas",
    "name": "QBela Vegetariana",
    "description": "Pão de forma, hambúrguer vegetariano, queijo, ovo e batata",
    "variant": "",
    "cents": 1200
  },
  {
    "id": "2-8-1",
    "category": "QFrancesinhas",
    "name": "QBela de Frango",
    "description": "Pão de forma, fiambre, linguiça, bife de frango, queijo, ovo e batatas",
    "variant": "Meia dose",
    "cents": 940
  },
  {
    "id": "2-8-2",
    "category": "QFrancesinhas",
    "name": "QBela de Frango",
    "description": "Pão de forma, fiambre, linguiça, bife de frango, queijo, ovo e batatas",
    "variant": "Inteira",
    "cents": 1080
  },
  {
    "id": "3-1-1",
    "category": "QHambúrguer",
    "name": "Madeirense",
    "description": "Bolo do caco, manteiga d’alho, queijo cheddar, alface, 120 g de carne de vaca, bacon, ovo, maionese e batatas",
    "variant": "",
    "cents": 1050
  },
  {
    "id": "3-2-1",
    "category": "QHambúrguer",
    "name": "Madeirense Vegetariano",
    "description": "Bolo do caco, manteiga d’alho, queijo cheddar, alface, hambúrguer vegetariano, ovo, maionese e batatas",
    "variant": "",
    "cents": 1090
  },
  {
    "id": "3-3-1",
    "category": "QHambúrguer",
    "name": "Madeirense Frango",
    "description": "Bolo do caco, manteiga d’alho, queijo cheddar, alface, hambúrguer de frango, bacon, ovo, maionese e batatas",
    "variant": "",
    "cents": 1090
  },
  {
    "id": "4-1-1",
    "category": "QPratos",
    "name": "Picado Madeirense",
    "description": "Carne de vaca aos cubos, cogumelos, molho madeirense e batatas",
    "variant": "Meia dose",
    "cents": 1050
  },
  {
    "id": "4-1-2",
    "category": "QPratos",
    "name": "Picado Madeirense",
    "description": "Carne de vaca aos cubos, cogumelos, molho madeirense e batatas",
    "variant": "1 dose",
    "cents": 1290
  },
  {
    "id": "4-2-1",
    "category": "QPratos",
    "name": "QBelo Prego em Prato",
    "description": "Bife de vaca ou frango, ovo, batatas, queijo, fiambre, alface e tomate",
    "variant": "",
    "cents": 990
  },
  {
    "id": "5-1-1",
    "category": "QCachorro",
    "name": "Cachorro Madeirense",
    "description": "Bolo do caco, manteiga d’alho, fiambre, queijo, salsicha, ketchup, maionese, mostarda e batatas",
    "variant": "",
    "cents": 1080
  },
  {
    "id": "6-1-1",
    "category": "Prego Madeirense",
    "name": "Prego Madeirense",
    "description": "Bolo do caco, manteiga d’alho, queijo, fiambre, alface, maionese, bife, ovo e batatas",
    "variant": "",
    "cents": 820
  },
  {
    "id": "7-1-1",
    "category": "QPequeninos",
    "name": "Prego Mini em prato",
    "description": "Bife, queijo, fiambre, ovo e batatas",
    "variant": "",
    "cents": 730
  },
  {
    "id": "7-2-1",
    "category": "QPequeninos",
    "name": "Mini Hambúrguer",
    "description": "Pão de hambúrguer, hambúrguer de 80 g, queijo cheddar, ketchup e batatas",
    "variant": "",
    "cents": 780
  },
  {
    "id": "7-3-1",
    "category": "QPequeninos",
    "name": "Salsicha, batata e ovo",
    "description": "",
    "variant": "",
    "cents": 590
  },
  {
    "id": "8-1-1",
    "category": "QAcompanhamentos",
    "name": "Batatas Fritas (individual)",
    "description": "",
    "variant": "",
    "cents": 280
  },
  {
    "id": "8-2-1",
    "category": "QAcompanhamentos",
    "name": "Salada Mista",
    "description": "Alface, cenoura e tomate",
    "variant": "",
    "cents": 450
  },
  {
    "id": "9-1-1",
    "category": "QSobremesas",
    "name": "QPote",
    "description": "Kinder ou Doce da Casa",
    "variant": "",
    "cents": 450
  },
  {
    "id": "9-2-1",
    "category": "QSobremesas",
    "name": "Bolo Mousse",
    "description": "",
    "variant": "",
    "cents": 450
  },
  {
    "id": "9-3-1",
    "category": "QSobremesas",
    "name": "Cheesecake",
    "description": "Nutella ou Frutos Vermelhos",
    "variant": "",
    "cents": 450
  },
  {
    "id": "9-4-1",
    "category": "QSobremesas",
    "name": "Pudim Abade Priscos",
    "description": "",
    "variant": "",
    "cents": 430
  },
  {
    "id": "10-1-1",
    "category": "QSangrias",
    "name": "Sangria Espumante 1 L",
    "description": "Maracujá ou Frutos Vermelhos",
    "variant": "",
    "cents": 1590
  },
  {
    "id": "10-2-1",
    "category": "QSangrias",
    "name": "Sangria Verde Branco 1 L",
    "description": "Maracujá ou Frutos Vermelhos",
    "variant": "",
    "cents": 1290
  },
  {
    "id": "10-3-1",
    "category": "QSangrias",
    "name": "Copo Sangria VB (0,25 L)",
    "description": "Maracujá ou Frutos Vermelhos",
    "variant": "",
    "cents": 490
  },
  {
    "id": "11-1-1",
    "category": "QBebidas",
    "name": "Cerveja Coral (0,33 L)",
    "description": "",
    "variant": "",
    "cents": 200
  },
  {
    "id": "11-2-1",
    "category": "QBebidas",
    "name": "Cerveja Coral Preta (0,33 L)",
    "description": "",
    "variant": "",
    "cents": 220
  },
  {
    "id": "11-3-1",
    "category": "QBebidas",
    "name": "O Elegante Fino (0,20 L)",
    "description": "",
    "variant": "",
    "cents": 150
  },
  {
    "id": "11-4-1",
    "category": "QBebidas",
    "name": "O Belo Príncipe (0,30 L)",
    "description": "",
    "variant": "",
    "cents": 200
  },
  {
    "id": "11-5-1",
    "category": "QBebidas",
    "name": "Quero é Caneca (0,40 L)",
    "description": "",
    "variant": "",
    "cents": 250
  },
  {
    "id": "11-6-1",
    "category": "QBebidas",
    "name": "Cerveja Super Bock, Sagres (0,33 L)",
    "description": "",
    "variant": "",
    "cents": 170
  },
  {
    "id": "11-7-1",
    "category": "QBebidas",
    "name": "Cerveja s/Álcool (Sagres 0,33 L)",
    "description": "",
    "variant": "",
    "cents": 180
  },
  {
    "id": "11-8-1",
    "category": "QBebidas",
    "name": "A Campeona (Heineken 0,25 L)",
    "description": "",
    "variant": "",
    "cents": 180
  },
  {
    "id": "11-9-1",
    "category": "QBebidas",
    "name": "Ser Original (Bohemia 0,33 L)",
    "description": "",
    "variant": "",
    "cents": 230
  },
  {
    "id": "11-10-1",
    "category": "QBebidas",
    "name": "La Bandida (0,33 L)",
    "description": "",
    "variant": "",
    "cents": 280
  },
  {
    "id": "11-11-1",
    "category": "QBebidas",
    "name": "Receita",
    "description": "",
    "variant": "Copo 0,25 L",
    "cents": 420
  },
  {
    "id": "11-11-2",
    "category": "QBebidas",
    "name": "Receita",
    "description": "",
    "variant": "1 L",
    "cents": 1060
  },
  {
    "id": "11-12-1",
    "category": "QBebidas",
    "name": "Brisa Maracujá (0,36 L)",
    "description": "",
    "variant": "",
    "cents": 250
  },
  {
    "id": "11-13-1",
    "category": "QBebidas",
    "name": "Refrigerantes (0,33 L)",
    "description": "Coca-Cola, Coca-Cola Zero, Seven Up, FuzeTea, Sumol",
    "variant": "",
    "cents": 220
  },
  {
    "id": "11-14-1",
    "category": "QBebidas",
    "name": "Água",
    "description": "",
    "variant": "0,50 L",
    "cents": 120
  },
  {
    "id": "11-14-2",
    "category": "QBebidas",
    "name": "Água",
    "description": "",
    "variant": "1 L",
    "cents": 200
  },
  {
    "id": "11-15-1",
    "category": "QBebidas",
    "name": "Água das Pedras (0,25 L)",
    "description": "",
    "variant": "",
    "cents": 150
  },
  {
    "id": "11-16-1",
    "category": "QBebidas",
    "name": "Carvalhelhos (0,25 L)",
    "description": "",
    "variant": "",
    "cents": 150
  },
  {
    "id": "11-17-1",
    "category": "QBebidas",
    "name": "Pedras Sabores (0,25 L)",
    "description": "",
    "variant": "",
    "cents": 160
  },
  {
    "id": "12-1-1",
    "category": "QCafés",
    "name": "Café",
    "description": "",
    "variant": "",
    "cents": 90
  },
  {
    "id": "12-2-1",
    "category": "QCafés",
    "name": "Descafeinado",
    "description": "",
    "variant": "",
    "cents": 90
  },
  {
    "id": "12-3-1",
    "category": "QCafés",
    "name": "Carioca",
    "description": "",
    "variant": "",
    "cents": 80
  },
  {
    "id": "12-4-1",
    "category": "QCafés",
    "name": "Chá",
    "description": "",
    "variant": "",
    "cents": 120
  },
  {
    "id": "13-1-1",
    "category": "QDigestivo",
    "name": "Poncha (7,5 cl)",
    "description": "",
    "variant": "",
    "cents": 410
  },
  {
    "id": "13-2-1",
    "category": "QDigestivo",
    "name": "Mini Poncha (2,5 cl)",
    "description": "",
    "variant": "",
    "cents": 200
  },
  {
    "id": "13-3-1",
    "category": "QDigestivo",
    "name": "Vinho Porto",
    "description": "",
    "variant": "",
    "cents": 250
  },
  {
    "id": "13-4-1",
    "category": "QDigestivo",
    "name": "Whisky Novo",
    "description": "",
    "variant": "",
    "cents": 370
  },
  {
    "id": "13-5-1",
    "category": "QDigestivo",
    "name": "Croft",
    "description": "",
    "variant": "",
    "cents": 250
  },
  {
    "id": "13-6-1",
    "category": "QDigestivo",
    "name": "Cuba",
    "description": "",
    "variant": "",
    "cents": 360
  },
  {
    "id": "13-7-1",
    "category": "QDigestivo",
    "name": "Licor Beirão",
    "description": "",
    "variant": "",
    "cents": 300
  },
  {
    "id": "13-8-1",
    "category": "QDigestivo",
    "name": "Favaito/Martinito",
    "description": "",
    "variant": "",
    "cents": 160
  }
];
function total(lines){return lines.reduce((sum,line)=>{if(!Number.isSafeInteger(line.quantity)||line.quantity<1||!Number.isSafeInteger(line.cents)||line.cents<0)throw new Error('Linha inválida');const next=sum+line.quantity*line.cents;if(!Number.isSafeInteger(next))throw new Error('Total inválido');return next;},0);}
function add(lines,id,notes=''){const item=catalog.find(x=>x.id===id);if(!item)throw new Error('Artigo inválido');const note=String(notes).trim();const match=lines.find(x=>x.id===id&&x.notes===note&&x.cents===item.cents);return match?lines.map(x=>x===match?{...x,quantity:x.quantity+1}:x):[...lines,{...item,notes:note,quantity:1}];}
root.QPOrderCore=Object.freeze({catalog:Object.freeze(catalog.map(Object.freeze)),total,add});
})(typeof globalThis!=='undefined'?globalThis:this);
