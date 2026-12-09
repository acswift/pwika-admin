//————————————————————————————————————————

function obscurify(email){
  var results = email;

  // reverse order
  var tmp = results.split('').reverse().join('');
  results = tmp;

  // increment ascii by 1
  var letters = results.split('');
  var tmp = '';
  for (var x=0; x<letters.length; x++){
    ascii = letters[x].charCodeAt(0) + 1;
    tmp += String.fromCharCode(ascii);
  }
  results = tmp;

  // urlencode
  results = encodeURIComponent(results);

  // add random characters between each
  var tmp = oneRandomChar();
  for (var x=0; x<results.length; x++)
    tmp += results.substr(x, 1) + oneRandomChar();
  results = tmp;

  // replace % with _
  tmp = results.replace(/%/g, '_');
  results = tmp;

  // return results
  return results;
}

//————————————————————————————————————————

function descurify(email){
  var results = email;

  // replace % with _
  tmp = results.replace(/_/g, '%');
  results = tmp;

  // keep every 2nd character
  var tmp = '';
  for (var x=1; x<results.length-1; x=x+2)
    tmp += results.substr(x,1);
  results = tmp;
  
  // urldecode
  results = decodeURIComponent(results);

  // decrement ascii by 1
  var letters = results.split('');
  var tmp = '';
  for (var x=0; x<letters.length; x++){
    ascii = letters[x].charCodeAt(0) - 1;
    tmp += String.fromCharCode(ascii);
  }
  results = tmp;

  // reverse order
  var tmp = results.split('').reverse().join('');
  results = tmp;

  return results;
}

//————————————————————————————————————————

function oneRandomChar(){
  var initStr = 'abcdefghijklmnopqrstuvwxyz0123456789';
  var whichChar = Math.round(Math.random() * initStr.length);
  var thisChar = initStr.substr(whichChar, 1);
  if (thisChar.length == 1)
    return thisChar;
  else return oneRandomChar();
}

//———————————————————————————————————————— fin
