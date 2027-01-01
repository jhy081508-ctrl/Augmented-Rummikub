const {fixture,read}=require("./fixture.cjs")
for(const test of ["seasonSix","roomBots"]){
 fixture(read("tests/"+test+".luau").replaceAll("../src/","./src/"))
}