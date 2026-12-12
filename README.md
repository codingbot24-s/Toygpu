
this project is just for learing how gpu and graphics driver works from user space graphics api to umd (usermode driver) and kmd(kernel mode driver) and my own emulated device in qemu that will send commands to actual host gpu this is just high level architecture


kernel is linux kernel
qemu is quick emu 
share is so i can see the locally builded kernel modules on guest via qemus 9p 
umd user mode driver
kmd kernel mode driver
buildroot provide us with filesystem and other utils
